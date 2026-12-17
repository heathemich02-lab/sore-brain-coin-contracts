# GitHub and Firepan — use only after founder approval

Keep this archive local while approval is pending. The Firepan free form accepts only a public GitHub repository URL. Publishing the source will make the snapshot public, even if you later remove it. The scan is preliminary and does not require a deployment.

1. Extract this ZIP. Open a new dedicated repository under the approved GitHub account. Use a fresh repository so no existing project files or commit history are included. Set it public only after the founder authorises public disclosure.
2. In GitHub, select the upload-existing-files link on the empty repository, or **Add file → Upload files**. Upload the extracted contents, including the contracts and node_modules folders and .gitattributes. Keep README.md at the repository root. Upload the extracted files, not the ZIP.
3. Check the upload list before committing. In particular verify that contracts/ScheduledBudgetMiner.sol, node_modules/@openzeppelin/contracts/utils/math/Math.sol, guarded-50-input.json and guarded-50-artifact.json are present. Keep the included dependency subtree. Commit the snapshot and record the commit SHA. If you use local Git and a global ignore rule hides node_modules, explicitly stage only the included dependency subtree.
4. Verify the committed checkout with python verify_build.py. When public disclosure and Firepan submission are both authorised, paste the repository URL into the free scan form. Save the raw results with the commit SHA and review them as automated findings.

References
- https://docs.github.com/en/repositories/creating-and-managing-repositories/creating-a-new-repository
- https://docs.github.com/en/repositories/working-with-files/managing-files/adding-a-file-to-a-repository
- https://firepan.com/free-smart-contract-audit/
