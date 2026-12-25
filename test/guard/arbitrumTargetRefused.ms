// GUARD-CHECK-FAIL geass/arbitrum requires --os=bare --cpu=wasm32 --mm=manual
// The Arbitrum SDK calls the vm_hooks imports of a Stylus program, which no other target links.
// RED MEANS: a contract built for the wrong target compiles, and fails when it is activated.
import { Word } from "geass/arbitrum";

console.log("x");
