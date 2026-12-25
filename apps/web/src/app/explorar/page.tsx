import type { Metadata } from "next";
import { Explore } from "./explore";

export const metadata: Metadata = {
  title: "Explorar imóveis | Núcleo",
  description: "Explore o catálogo demonstrativo do Núcleo por região e modalidade.",
  robots: { index: false, follow: false },
};

export default function ExplorePage() {
  return <Explore/>;
}
