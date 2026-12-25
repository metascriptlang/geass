import { logU64, securityTxt } from "geass/solana";

when (withSecurityTxt) {
	securityTxt({ name: "probe", projectUrl: "https://example.org", contacts: "email:probe@example.org", policy: "none" });
}
logU64(7);
