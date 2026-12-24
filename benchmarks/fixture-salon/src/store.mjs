import { readFile, rename, writeFile } from "node:fs/promises";

const EMPTY = { businesses: [], users: [], services: [], bookings: [], payments: [], outbox: [], audit: [] };

// Everything lives in memory and is written to one JSON file after each change.
export async function openStore(file) {
  let data = structuredClone(EMPTY);
  if (file) {
    try {
      data = { ...data, ...JSON.parse(await readFile(file, "utf8")) };
    } catch (err) {
      if (err.code !== "ENOENT") throw err;
    }
  }
  let writing = Promise.resolve();
  const write = async () => {
    if (!file) return;
    await writeFile(`${file}.tmp`, JSON.stringify(data, null, 2));
    await rename(`${file}.tmp`, file);
  };
  return {
    data,
    save() {
      writing = writing.then(write);
      return writing;
    }
  };
}
