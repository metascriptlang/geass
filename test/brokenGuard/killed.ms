import { execFileResult, pid } from "std/process";

execFileResult("kill", ["-9", `${pid}`]);
