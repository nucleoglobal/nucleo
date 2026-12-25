import { foundation } from "../lib/foundation";

export default function Home() {
  return (
    <main className="foundation">
      <div className="identity">
        <span className="mark" aria-hidden="true">N</span>
        <span className="wordmark">NÚCLEO</span>
      </div>
      <div className="content">
        <p className="status"><span aria-hidden="true" /> Ambiente de desenvolvimento</p>
        <h1>O mercado imobiliário, conectado pela inteligência.</h1>
        <p>Fundação local do projeto Núcleo. Os módulos de busca, anúncios e gestão ainda serão implementados.</p>
      </div>
      <footer>
        <span>Versão {foundation.version}</span>
        <span>Sem conexão com dados reais</span>
      </footer>
    </main>
  );
}
