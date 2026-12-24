import { createApp } from "./server.mjs";

const port = Number(process.env.PORT ?? 3000);
const { server } = await createApp({ dataFile: process.env.DATA_FILE ?? "data.json" });
server.listen(port, () => console.log(`Bookwell is running on http://localhost:${port}`));
