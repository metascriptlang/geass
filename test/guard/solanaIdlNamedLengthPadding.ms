// GUARD-CHECK-FAIL 'Pet' has 5 byte(s) of C padding before field 'xp'
import { Mutable, Signer } from "geass/solana";
import { anchorIdl } from "geass/solana/idl";

const MOODS: int32 = 3;

enum PetOp {
	Feed,
}

struct Pet {
	moods: uint8[MOODS];
	xp: uint64;
}

struct FeedAccounts {
	owner: Signer;
	pet: Mutable<Pet>;
}

console.log(anchorIdl<PetOp>({
	name: "pets",
	address: "",
	Feed: [FeedAccounts],
	accounts: [Pet],
	events: [],
	errors: "",
}));
