// GUARD-OS bare --cpu=sbf
// GUARD-CHECK-FAIL 'Guarded' extends 'Gate<Signer>', whose fields accounts<T>() cannot read: a base with type arguments is not supported; extend a struct that has none
// GUARD-CHECK-FAIL 'FarDerived' extends 'FarBase', whose fields accounts<T>() cannot read: no struct named 'FarBase' is imported where accounts<T>() is called; import it there under that name
// GUARD-CHECK-FAIL imported where accounts<T>() is called
// accounts<T>() verifies the fields a struct inherits ahead of its own, from each base's
// declaration. A base whose declaration it cannot read is refused: one with type arguments, and
// one declared in another module that is not imported where accounts<T>() is called.
// RED MEANS: accounts<T>() built a struct whose inherited Signer no verifier checked.
import { ProgramError, Signer, Writable, accounts, failWith } from "geass/solana";
import { FarDerived } from "./fixtures/solanaFarBase";

export struct Gate<T> { authority: T; }
export struct Guarded extends Gate<Signer> { target: Writable; }

function run(): Result<uint64, ProgramError> {
	const x = try accounts<Guarded>(); // GUARD-REFUSED
	const y = try accounts<FarDerived>(); // GUARD-REFUSED
	return Result.ok(x.authority.lamports() + x.target.lamports() + y.owner.lamports());
}

function main(): void {
	const result = run();
	if (!result.ok) { failWith(result.error); }
}

main();
