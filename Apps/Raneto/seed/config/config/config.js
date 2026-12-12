// Raneto configuration, seeded by the Yundera store listing (create-if-absent:
// once it exists, it is yours to edit, and LinuxServer's init leaves it alone).
// Differences from LinuxServer's /defaults/config.js:
//   - The whole app sits behind the AppShield gate (your server account), so
//     reading needs that sign-in. Raneto's own login, as upstream ships it,
//     guards the editor; its one account is `editor`, with a password generated
//     per install (RANETO_EDITOR_PASSWORD) instead of the default admin/password.
//   - The session secret comes from the environment (RANETO_SECRET, generated
//     per install by Maison) instead of a literal.
//   - The unused Google OAuth placeholders are left out.
import path from 'node:path';

const __dirname = import.meta.dirname;
const app_root = process.cwd(); // /app/raneto
const theme_dir = path.join(app_root, 'node_modules', '@raneto/theme-default');
const theme_name = 'dist';

const config = {
  // Your site title (format: page_title - site_title)
  site_title: 'Raneto Docs',

  // Empty: links follow the address the knowledge base is opened at.
  base_url: '',
  nowrap: true,
  path_prefix: '',

  // Used for the "Get in touch" page footer link
  support_email: '',

  copyright: `Copyright &copy; ${new Date().getFullYear()} Raneto Team`,

  excerpt_length: 400,
  page_sort_meta: 'sort',
  category_sort: true,
  show_on_home_default: true,
  show_on_menu_default: true,

  theme_dir,
  theme_name,

  // Pages are the Markdown files under /DATA/AppData/raneto/config/content/pages
  content_dir: path.join(__dirname, '..', 'content', 'pages'),
  public_dir: path.join(theme_dir, theme_name, 'public'),
  image_url: '/images',

  analytics: '',

  // The web editor (create, edit and delete pages and categories).
  allow_editing: true,

  // Raneto's own login (upstream defaults): editing needs it, reading does not
  // (the AppShield gate in front already requires your server account).
  authentication: true,
  authentication_for_edit: true,
  authentication_for_read: false,
  googleoauth: false,

  // The editor account. Its password is generated per install and shown in
  // Maison (tile menu > Credentials); it is read from the environment at start.
  credentials: [
    {
      username: 'editor',
      password: process.env.RANETO_EDITOR_PASSWORD,
    },
  ],

  // Signs Raneto's session cookie; generated per install (x-compose-app.secrets).
  secret: process.env.RANETO_SECRET,

  locale: 'en',
  searchExtraLanguages: ['ru'],
  datetime_format: 'Do MMM YYYY',
  rtl_layout: false,
  home_meta: {},

  table_of_contents: false,
  table_of_contents_options: {},

  menu_on_pages: true,
  menu_on_page_collapsible: true,
};

export default config;
