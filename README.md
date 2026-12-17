# Sore Brain Coin v1.17 guarded contract source

This repository snapshot contains the exact guarded Solidity source from the accepted v1.17 Review Edition. ScheduledBudgetMiner creates the capped SB token and the fixed-round beacon verifier. It enforces at least 86,400 seconds between deployment and first mining eligibility, verifies and tracks submitted work, accounts for reserve release, settles periods chronologically and supports deferred claims. The token has a 21 million SB cap and no premine or founder allocation. The snapshot is undeployed and intended for Base chain ID 8453.

## Compile and verify locally

Use Python 3 and the official native Solidity compiler **0.8.24+commit.e11b9ed9**. The verified compiler input uses optimizer enabled with 200 runs, Cancun EVM, IPFS bytecode metadata and the original OpenZeppelin remapping. All 15 source units, including OpenZeppelin and vendored beacon dependencies, are included. No npm installation or RPC is required.

From the repository folder:

    python verify_build.py

If the compiler is outside PATH, pass its path:

    python verify_build.py "C:\path\to\solc.exe"

The verifier compares every source file with the pinned Standard JSON input, compiles that input and compares the resulting bytecode, runtime template, immutable references and ABI with the accepted artifact. Keep the source directory names and line endings. SHA256SUMS pins every file in this package. See BUILD-VERIFICATION.txt for the successful local build output. Official compiler releases and checksums are available from https://binaries.soliditylang.org/.

| Accepted artifact identity | Hash |
|---|---|
| Compiler Standard JSON, SHA-256 | 5f2c95aeb1ab9d9b6ff453a462ef50aec313d62181ec55ba11485f73bf2fd8d6 |
| Guarded miner source, SHA-256 | bc7e4d555a7115ac67d7ae97ad81976feede33b7ce0d27fea961c3b84aedac5e |
| Creation bytecode, Keccak-256 | 0x1dc67eff36628c02ab6c3078cfd2cc41a1e2f9c2d39d7679c87e6b17cf65fceb |
| Runtime template, Keccak-256 | 0xe4596cc490f284cb08339af75f55951d25a75b20c9b698fa89ecffbbdf27e0e6 |
| ABI, SHA-256 | 629b02ff40b2d6a78a5696b86266ef2a213820cc85415d52ead6164aac98a195 |

Creation bytecode excludes constructor arguments. The runtime template predates immutable linking. Neither hash is a deployed production identity.
