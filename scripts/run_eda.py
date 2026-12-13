"""Execute the local notebook in a fresh project kernel and verify safe outputs."""
import hashlib
import json
import os
from pathlib import Path
import re
import sys
import shutil
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
NOTEBOOK = ROOT / "notebooks/retail_sales_eda.ipynb"
PYTHON = Path(sys.executable)
TEMP = ROOT / ".runtime" / "eda-temp"


def snapshot():
    files = [ROOT/"data/raw/olist.zip", *sorted((ROOT/"data/processed").glob("*.csv")),
             *sorted((ROOT/"outputs/sql").glob("Q*.csv"))]
    assert len(files) == 51
    return {p:hashlib.sha256(p.read_bytes()).digest() for p in files}


def main():
    TEMP.mkdir(parents=True, exist_ok=True)
    if not NOTEBOOK.exists():
        shutil.copyfile(NOTEBOOK.with_name("retail_sales_source.ipynb"), NOTEBOOK)
    before = snapshot()
    with TemporaryDirectory(dir=TEMP) as temp:
        for key in ("JUPYTER_RUNTIME_DIR","JUPYTER_CONFIG_DIR","JUPYTER_DATA_DIR",
                    "IPYTHONDIR","MPLCONFIGDIR","JUPYTER_PATH","TEMP","TMP"):
            folder = Path(temp)/key
            folder.mkdir()
            os.environ[key] = str(folder)
        os.environ["PYTHONDONTWRITEBYTECODE"] = "1"
        os.environ["RETAIL_EDA_PYTHON"] = str(PYTHON)
        os.environ["MPLBACKEND"] = "Agg"
        kernel = Path(os.environ["JUPYTER_PATH"])/"kernels"/"retail-local"
        kernel.mkdir(parents=True)
        (kernel/"kernel.json").write_text(json.dumps({
            "argv":[str(PYTHON),"-B","-m","ipykernel_launcher","-f","{connection_file}"],
            "display_name":"Retail local","language":"python","metadata":{"supported_encryption":["curve"]}}),encoding="utf8")
        import nbformat
        from nbclient import NotebookClient
        from dotenv import dotenv_values
        from PIL import Image
        nb = nbformat.read(NOTEBOOK,as_version=4)
        nbformat.validate(nb)
        from traitlets.config import Config
        config = Config()
        config.KernelManager.transport_encryption = "required"
        client = NotebookClient(nb,config=config,kernel_name="retail-local",timeout=180,
                                resources={"metadata":{"path":str(ROOT)}})
        client.km = client.create_kernel_manager()
        assert client.km.transport_encryption == "required"
        client.owns_km = True
        try:
            client.execute()

        except Exception as exc:
            for i,c in enumerate(nb.cells):
                for output in c.get("outputs",[]):
                    if output.output_type=="error":
                        print("Failed cell",i+1,output.ename)
                        if output.ename in ("TypeError","AttributeError","KeyError","ImportError","ValueError"):
                            print(re.sub(r"[a-fA-F0-9]{32,}", "[redacted]",output.evalue)[:160])
            raise SystemExit(type(exc).__name__) from None
        code = [c for c in nb.cells if c.cell_type=="code"]
        assert [c.execution_count for c in code]==list(range(1,len(code)+1))
        text = []
        images = 0
        for cell in code:
            for output in cell.outputs:
                assert output.output_type!="error"
                text.append(output.get("text",""))
                for kind,value in output.get("data",{}).items():
                    if kind=="image/png":
                        images += 1
                    else:
                        text.append(str(value))
        rendered = "\n".join(text)
        assert not re.search(r"(?i)\b[0-9a-f]{32}\b|customer_(unique_)?id|postgresql://|db_password",rendered)
        settings = dotenv_values(ROOT/".env",interpolate=False)
        for key in ("DB_PASSWORD","READER_PASSWORD"):
            assert settings[key] not in rendered
        charts = sorted((ROOT/"outputs/eda").glob("*.png"))
        assert images == len(charts) == 20
        for chart in charts:
            with Image.open(chart) as im:
                assert im.width >= 1400
                im.verify()
        assert before == snapshot()
        nbformat.validate(nb)
        nbformat.write(nb,NOTEBOOK)
        print(f"PASS {len(code)} cells, {images} PNGs, 51 unchanged inputs, no secret or buyer ID matches")


if __name__ == "__main__":
    main()
