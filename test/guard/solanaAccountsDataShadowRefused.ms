// GUARD-OS bare --cpu=sbf
// GUARD-CHECK-FAIL accounts<ThinTake>(): @hasOne on field 'vault': 'vault' must be Owned<T>, Mutable<T> or Delegated<T> of a struct with a field 'owner'
// A decorator names a field of the struct the account was declared with: ThinTake's vault holds a ThinVault without
// an owner, and the ThinVault declared here, which has one, does not answer for it.
// RED MEANS: @hasOne was resolved against the fields of a struct the account does not hold.
import { ProgramError, Pubkey, accounts, failWith } from "geass/solana";
import { ThinTake } from "./fixtures/solanaShadowedData";

struct ThinVault { owner: Pubkey; limit: uint64; }

function run(): Result<uint64, ProgramError> {
	const thin = try accounts<ThinTake>();
	return Result.ok(thin.owner.lamports() + (sizeof(ThinVault) as uint64));
}

const result = run();
if (!result.ok) { failWith(result.error); }
