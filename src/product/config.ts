import { CowrieLaunch8fadAbi, CowrieLaunch8fadAddress } from "../contracts";
import { chain } from "../lib/chain";
import { toHex } from "viem";
import type { Action, Field, Snapshot } from "./types";
import { amount, integer, text, walletAddress } from "./types";

export const address = CowrieLaunch8fadAddress[chain.id];
export const abi = CowrieLaunch8fadAbi;
export const display = {
  "note": "The publisher can collect after the deadline if the goal is met. If the fund falls short, each contributor can claim their full pledge back.",
  "empty": "No pledges have cleared yet. Help get the first lamp funded.",
  "ledger": "Recent pledges",
  "actionTitle": "Pledge to the fund",
  "metricLabels": [
    "Raised",
    "Goal",
    "Closes"
  ],
  "units": [
    "gd",
    "gd",
    "date"
  ],
  "rowUnit": "gd",
  "mark": "ϟ",
  "progress": "Pledge progress towards the lamp fund goal"
};
export function actions(data: Snapshot, account: string): Action[] {
  switch (data.metrics[3]) {
    case 1n: return [{ button: "Send pledge", done: "Pledge confirmed", method: "pledge",
      fields: [{ key: "amount", label: "Amount (G$)", kind: "amount", example: "100" }], args: (v) => [amount(v.amount)], spend: (v) => amount(v.amount) }];
    case 2n: return [{ button: "Claim pledge refund", done: "Refund received", method: "claimRefund" }];
    case 3n: return [{ button: "Collect campaign funds", done: "Fund collected", method: "collectFund" }];
    default: return [];
  }
}
