// GUARD-OS bare --cpu=sbf -d:programId=B7ihZyoXZ1fwAY3TugkiFJ6SXkzJwMuQrxrekBaSmn32 -d:programKeypair=test/guard/fixtures/solanaDeployKeypair.json
// GUARD-CHECK-FAIL the build declares programId B7ihZyoXZ1fwAY3TugkiFJ6SXkzJwMuQrxrekBaSmn32, but the deploy keypair
// GUARD-CHECK-FAIL is program Fg6PaFpoGXkYsidMpWTK6W2BeZ7FEfcYkg476zPFsLnS: set programId to Fg6PaFpoGXkYsidMpWTK6W2BeZ7FEfcYkg476zPFsLnS
// The deploy keypair must hold the declared program id, as `anchor keys sync` keeps declare_id! equal to it.
// RED MEANS: a build deploys at one address while its folded PDAs and its IDL name another.
import { ProgramError, failWith, instruction } from "geass/solana";

enum Op { Ping }

function dispatch(): Result<uint64, ProgramError> {
	return match (try instruction<Op>()) {
		Op.Ping => Result.ok(0),
	};
}

function entry(): void {
	const result = dispatch();
	if (!result.ok) { failWith(result.error); }
}

entry();
