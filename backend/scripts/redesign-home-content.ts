import "dotenv/config";
import { prisma } from "../src/db.js";

const home = await prisma.contentDocument.findUniqueOrThrow({ where: { key: "home" } });
const current = (home.draft as Record<string, unknown>) ?? {};
const next = {
  ...current,
  slides: [
    { title: "Unity · Welfare · Progress", body: "Bringing our communities together through unity, education, social welfare and community development.", imageId: null },
    { title: "Together for a stronger community", body: "Accessible community services, equal opportunities and support for all our people.", imageId: null },
  ],
  aboutPreview: "An organization bringing our communities together through unity, education, social welfare and community development.",
  vision: { title: "Our Vision", body: "To build an educated, united and empowered community rooted in cultural values and equal opportunities.", imageId: null },
  mission: { title: "Our Mission", body: "To provide accessible community services, promote welfare and education, and create opportunities for all our people.", points: [] },
};
const version = home.publishedVersion + 1;
await prisma.contentDocument.update({ where: { key: "home" }, data: { draft: next, published: next, publishedVersion: version, publishedAt: new Date(), revisions: { create: { version, data: next } } } });
console.info(`[home] published redesigned home content v${version}`);
await prisma.$disconnect();
