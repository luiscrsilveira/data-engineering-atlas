import starlight from '@astrojs/starlight';
import { defineConfig } from 'astro/config';

export default defineConfig({
  site: 'https://luiscrsilveira.github.io',
  base: '/data-engineering-atlas',
  integrations: [
    starlight({
      title: 'Data Engineering Atlas',
      social: [{ icon: 'github', label: 'GitHub', href: 'https://github.com/luiscrsilveira/data-engineering-atlas' }],
      sidebar: [
        { label: 'Map', link: '/' },
        { label: 'Oracle Database', items: ['nodes/oracle-partitioning'] },
      ],
    }),
  ],
  vite: { server: { fs: { allow: ['..'] } } },
});
