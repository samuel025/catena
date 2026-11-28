// Recorded sequences on the current deployment (docs/SUBMISSION.md). Public transaction hashes only: the page reads each
// transaction and its block time from the chains, so nothing here is a measured number.
export const LOOP = {
  wallet: "0xcA3696b220344cFb9c7A46d445349028d22a5E53",
  steps: [
    { chain: "base", label: "Borrowed event", sub: "Loan opened on Base", tx: "0x2b8673d4877242548576d2fb04107b06d62be7d334d6371b39e3dd4cc288948a" },
    { chain: "base", label: "Repaid on time", sub: "The event the clock starts from", tx: "0x937bc5f02ec430c7c532dfe9104678f699947ad90fd73e402f3bbc0256fe970a", origin: true },
    { chain: "lasna", label: "Scored on Lasna", sub: "Passport updated, MLP run, callbacks requested", tx: "0x7289ac6120751a7cb7c708ba2678e71fbf95865c8432a4e478ab8de3064e5d89" },
    { chain: "base", label: "Quota set on Base", sub: "Callback to the same chain", tx: "0xf10bf4a0f77a6b54234b73745b92a681d3e8aa2370d2f1db0169c02ffce1c59d" },
    { chain: "unichain", label: "Quota set on Unichain", sub: "Callback to the other chain", tx: "0x14969dd1775bd880902d43b746161654a190ced71a2f119cb782f4e5092cc50c" },
  ],
};

// A pool admitted after deployment catches up on the same wallet: it starts at its starter quota, the wallet asks for a
// sync, and the pool receives its share of the wallet's existing limit.
export const JOIN = {
  wallet: LOOP.wallet,
  steps: [
    { chain: "lasna", label: "CreditLinePool admitted", sub: "addPool: 20% share taken from the reserve", tx: "0xc4c367fd6f6c022a1ed7e445fc79284a2ad09ca63f9be28ae9394a398e44073f" },
    { chain: "base", label: "Sync requested", sub: "The new pool only knew the starter quota (0.8)", tx: "0x071a2958d9ff5a1341b5c5a65a116f0f05494ec2c4f8189f7148260f3fa7ab13", origin: true },
    { chain: "lasna", label: "Answered on Lasna", sub: "Record unchanged, current quota sent to the new pool only", tx: "0xa23ff8b50fe9d93849eac9811f69194164326e9aca5484fbcc4dd9509ecd84be" },
    { chain: "base", label: "Quota set on CreditLinePool", sub: "4: its 20% of the wallet's tier-1 limit", tx: "0x477a80d5cb0ce8e3b08c4315721ff5fc2c6a3ea34fe7eb6615da54fd03a3d7bb" },
  ],
};
