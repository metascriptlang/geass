// GUARD-CHECK-FAIL anchorIdl: type 'ListedClass' must be a struct visible where anchorIdl is called; import it there, and declare it with 'struct' when it is a class
// GUARD-CHECK-FAIL anchorIdl: account 'config' holds 'Owned<SeedClass>': 'SeedClass' is a class, and an account type is a struct, a fixed wire layout: declare it with 'struct' instead of 'class'
// GUARD-CHECK-FAIL anchorIdl: account 'config' holds 'Owned<AliasOfAliasedClass>': 'AliasedClass' is a class, and an account type is a struct, a fixed wire layout: declare it with 'struct' instead of 'class'
// GUARD-CHECK-FAIL anchorIdl: account 'config' holds 'Mutable<AliasOfMutableClass>': 'MutableClass' is a class, and an account type is a struct, a fixed wire layout: declare it with 'struct' instead of 'class'
// GUARD-CHECK-FAIL anchorIdl: account 'config' holds 'Owned<AliasOfMode>', and its data is not a struct, so a field of it cannot be named in a seed
import { Mutable, Owned, Pubkey, Signer, Writable, bump, seeds } from "geass/solana";
import { anchorIdl } from "geass/solana/idl";

enum Op { Read }

class ListedClass { owner: Pubkey; }
class SeedClass { owner: Pubkey; }
class AliasedClass { owner: Pubkey; }
class MutableClass { owner: Pubkey; }
type AliasOfAliasedClassOnce = AliasedClass;
type AliasOfAliasedClass = AliasOfAliasedClassOnce;
type AliasOfMutableClass = MutableClass;
enum Mode { Idle, Busy }
type AliasOfMode = Mode;
struct ListAccounts { owner: Signer; }
struct SeedAccounts { config: Owned<SeedClass>; @seeds("v", config.owner) @bump vault: Writable; }
struct AliasedAccounts { config: Owned<AliasOfAliasedClass>; @seeds("v", config.owner) @bump vault: Writable; }
struct MutableAccounts { config: Mutable<AliasOfMutableClass>; @seeds("v", config.owner) @bump vault: Writable; }
struct ModeAccounts { config: Owned<AliasOfMode>; @seeds("v", config.owner) @bump vault: Writable; }

console.log(anchorIdl<Op>({ name: "listed", address: "", Read: [ListAccounts], accounts: [ListedClass], events: [], errors: "" })); // GUARD-REFUSED
console.log(anchorIdl<Op>({ name: "seeded", address: "", Read: [SeedAccounts], accounts: [], events: [], errors: "" })); // GUARD-REFUSED
console.log(anchorIdl<Op>({ name: "aliased", address: "", Read: [AliasedAccounts], accounts: [], events: [], errors: "" })); // GUARD-REFUSED
console.log(anchorIdl<Op>({ name: "mutable", address: "", Read: [MutableAccounts], accounts: [], events: [], errors: "" })); // GUARD-REFUSED
console.log(anchorIdl<Op>({ name: "mode", address: "", Read: [ModeAccounts], accounts: [], events: [], errors: "" })); // GUARD-REFUSED
