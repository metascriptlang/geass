import { gzip } from "std/compress";
import { readFileBytes, writeFileBytes } from "std/fs";
import { argv } from "std/process";

const model = readFileBytes(argv[1]);
if (!model.ok) throw new Error(`${argv[1]}: ${model.error.message}`);
const packed = gzip(model.value, 9);
if (!packed.ok) throw new Error(`${argv[1]}: ${packed.error.message}`);
const written = writeFileBytes(argv[2], packed.value);
if (!written.ok) throw new Error(`${argv[2]}: ${written.error.message}`);
