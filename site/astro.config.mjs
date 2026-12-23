import starlight from '@astrojs/starlight';
import { defineConfig } from 'astro/config';

export default defineConfig({
  site: 'https://luiscrsilveira.github.io',
  base: '/data-engineering-atlas',
  integrations: [
    starlight({
      title: 'Data Engineering Atlas',
      defaultLocale: 'root',
      locales: {
        root: { label: 'English', lang: 'en' },
        'pt-br': { label: 'Português (Brasil)', lang: 'pt-BR' },
      },
      social: [{ icon: 'github', label: 'GitHub', href: 'https://github.com/luiscrsilveira/data-engineering-atlas' }],
      sidebar: [
        { label: 'Map', translations: { 'pt-BR': 'Mapa' }, link: '/' },
        { label: 'Modeling', translations: { 'pt-BR': 'Modelagem' }, items: ['nodes/oracle-dimensional-modeling'] },
        { label: 'Oracle for data', translations: { 'pt-BR': 'Oracle para dados' }, items: ['nodes/oracle-plsql-etl'] },
        { label: 'Oracle Database', items: ['nodes/oracle-partitioning'] },
      ],
    }),
  ],
  vite: { server: { fs: { allow: ['..'] } } },
});
