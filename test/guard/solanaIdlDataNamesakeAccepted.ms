// anchorIdl reads the data of an account from the type the field holds, not from the name it was
// written with, so a struct this module declares under that name does not stand in for it. Each
// call below describes an account of another module whose data a key seed or an integer seed reads,
// while this module declares a struct of the same name with other fields.
// RED MEANS: anchorIdl refused an account whose data it can read, or read the seed's field from a
// struct the account does not hold.
import { Pubkey } from "geass/solana";
import { anchorIdl } from "geass/solana/idl";
import { KeyTake, RoundTake } from "./fixtures/solanaShadowedIdlTypes";

enum Op { Read }

struct KeyVault { owner: uint64; round: uint64; }
struct RoundVault { owner: Pubkey; round: uint8; }

console.log(anchorIdl<Op>({ name: "key", address: "", Read: [KeyTake], accounts: [], events: [], errors: "" }));
console.log(anchorIdl<Op>({ name: "round", address: "", Read: [RoundTake], accounts: [], events: [], errors: "" }));
