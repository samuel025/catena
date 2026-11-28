// Recorded sequences on the current deployment (docs/SUBMISSION.md). Public transaction hashes only: the page reads each
// transaction and its block time from the chains, so nothing here is a measured number.
export const LOOP = {
  wallet: "0x8D3538E6eEc726391808BdADD03fb6a26730787E",
  steps: [
    { chain: "base", label: "Borrowed event", sub: "Loan opened on Base", tx: "0xd66ddfdbc31a47f2ed32ab361ed1eb3cbab12fbb50835a872c5382931ebd203a" },
    { chain: "base", label: "Repaid on time", sub: "The event the clock starts from", tx: "0x2c39953d74908fbe958a352de9d5d223adcf195bc7ff4f6ad41ab0e478268775", origin: true },
    { chain: "lasna", label: "Scored on Lasna", sub: "Passport updated, MLP run, callbacks requested", tx: "0x022268643eca95dc992d4cd7b7aaab08617a7671d3b803ab765ac0f9ce5cd212" },
    { chain: "base", label: "Quota set on Base", sub: "Callback to the same chain", tx: "0xc8c95b97edc8612c56a95fd30183b52242752220ee2d83f894f03c09e56a0025" },
    { chain: "unichain", label: "Quota set on Unichain", sub: "Callback to the other chain", tx: "0xe88bddf01136faaf92ea1596c0bf24711d5e91098a5e348f2e18e8e5ca72a748" },
  ],
};

// A pool admitted after deployment: Catena configures it (its starter quota is its share of tier 0), then it catches up
// on the same wallet with one sync and receives its share of the wallet's existing limit.
export const JOIN = {
  wallet: LOOP.wallet,
  steps: [
    { chain: "lasna", label: "CreditLinePool admitted", sub: "addPool: 20% share taken from the reserve", tx: "0x712f836f017dd444b620eb5ea5ed391bc2f57e00a796afb02d7a235ef2c4b360" },
    { chain: "base", label: "Configured by Catena", sub: "Starter quota 0.8 (its 20% of tier 0), set by callback, not by the operator", tx: "0x664a47f166f37dba9aa3b5b19fee76df4c6feb34e10dfaa6ce3a76dd2cb8e318" },
    { chain: "base", label: "Sync requested", sub: "The new pool only knew the starter quota (0.8)", tx: "0x98245c65696093d94405861a2fe152b8229b04f0a70d2d081becb53b77e427f9", origin: true },
    { chain: "lasna", label: "Answered on Lasna", sub: "Record unchanged, current quota sent to the new pool only", tx: "0x7ffa673b1ab7b466df05c12b59790f78481496a9d085f18b0138758907e498aa" },
    { chain: "base", label: "Quota set on CreditLinePool", sub: "4: its 20% of the wallet's tier-1 limit", tx: "0x49d1531fb2e4018b3f9f01007ff23d003c2e8a4d7d207139de5ae137a5b63b5b" },
  ],
};
