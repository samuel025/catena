// One recorded full loop (docs/SUBMISSION.md, regenerate with script/trace_loop.sh). Public transaction hashes only.
// The page reads each transaction and its block time from the chains; nothing here is a measured number.
export const LOOP = {
  wallet: "0x280CDC267f8D1AC55486848375b39f182ABbaC5f",
  steps: [
    { chain: "base", label: "Borrowed event", sub: "Loan opened on Base", tx: "0xf4775476804efd8323d9ad194c214a9df57bb957eb9fa8ebf4e8b5fc48720487" },
    { chain: "base", label: "Repaid on time", sub: "The event the clock starts from", tx: "0x536fc069d132f33480075fd2dd14c5f0c26b395aca2a9a517bc1eb05e8f1edca", origin: true },
    { chain: "lasna", label: "Scored on Lasna", sub: "Passport updated, MLP run, callbacks requested", tx: "0x5bd416448caa1a1d5f47e855bcf9dd2e320457f496b5ddd33754ac7ca7cc52ab" },
    { chain: "base", label: "Quota set on Base", sub: "Callback to the same chain", tx: "0x7094aa39ccfd0530a2385eefa5faf251beb07a7dfbaa7c3c242dca7d52761177" },
    { chain: "unichain", label: "Quota set on Unichain", sub: "Callback to the other chain", tx: "0x302346ea95227e8747137c8efbb82fd223be88220c0fa205707a39f7fd03d872" },
  ],
};
