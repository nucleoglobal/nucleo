/** Explicit opt-in for real public SEO; private pages inherit noindex. */
export function publicIndexing(environment=process.env.NODE_ENV,enabled=process.env.NUCLEO_PUBLIC_INDEXING){return environment==="production"&&enabled==="true";}
export function publicRobots(){const index=publicIndexing();return {index,follow:index};}
export function demosEnabled(environment=process.env.NODE_ENV){return environment!=="production";}
