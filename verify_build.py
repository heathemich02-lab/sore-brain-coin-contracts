"""Verify the source checkout and reproduce the reviewed guarded artifact offline."""
import hashlib
import json
from pathlib import Path
import subprocess
import sys

root = Path(__file__).resolve().parent
compiler = sys.argv[1] if len(sys.argv) > 1 else "solc"
input_bytes = (root / "guarded-50-input.json").read_bytes()
artifact = json.loads((root / "guarded-50-artifact.json").read_bytes())
version = subprocess.check_output([compiler, "--version"], text=True)
if "0.8.24+commit.e11b9ed9" not in version:
    raise SystemExit("Use Solidity 0.8.24 commit e11b9ed9.")
input_hash = hashlib.sha256(input_bytes).hexdigest()
if input_hash != artifact["compilerInputSha256"]:
    raise SystemExit("Compiler input hash mismatch.")
for name, data in json.loads(input_bytes)["sources"].items():
    if (root / name).read_bytes() != data["content"].encode("utf-8"):
        raise SystemExit("Source does not match pinned compiler input: " + name)
run = subprocess.run([compiler, "--standard-json"], input=input_bytes,
                     stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True)
result = json.loads(run.stdout)
diagnostics = result.get("errors", [])
for item in diagnostics:
    print(item.get("formattedMessage", item))
if any(item["severity"] == "error" for item in diagnostics):
    raise SystemExit("Solidity compilation failed.")
contract = result["contracts"]["contracts/ScheduledBudgetMiner.sol"]["ScheduledBudgetMiner"]
runtime = contract["evm"]["deployedBytecode"]
for actual, expected, description in [
    ("0x" + contract["evm"]["bytecode"]["object"], artifact["bytecode"], "creation bytecode"),
    ("0x" + runtime["object"], artifact["runtimeTemplate"], "runtime template"),
    (runtime["immutableReferences"], artifact["immutableReferences"], "immutable references"),
    (contract["abi"], artifact["abi"], "ABI"),
]:
    if actual != expected:
        raise SystemExit("Mismatch: " + description)
print(f"PASS {len(json.loads(input_bytes)['sources'])} source units match the pinned input.")
print("PASS compiled creation bytecode, runtime template, immutable references and ABI match.")
print(f"Compiler diagnostics: {len(diagnostics)}")
print("Compiler input SHA-256:", input_hash)
print("Accepted creation Keccak-256:", artifact["creationKeccak256"])
print("Accepted runtime template Keccak-256:", artifact["runtimeTemplateKeccak256"])
