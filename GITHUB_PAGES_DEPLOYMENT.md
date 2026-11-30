# GitHub Pages deployment

1. Extract this ZIP.
2. Upload the contents of this folder (not the containing folder) to the repository root.
3. In GitHub, open Settings → Pages.
4. Choose Deploy from a branch, select `main` and `/(root)`, then Save.

The site uses relative CSS, JavaScript and navigation paths, so it works in a GitHub project repository and when `index.html` is opened locally. The menu preview is bundled into the storefront script, so it does not depend on a JSON fetch that browsers block for `file://` pages.

GitHub Pages is static hosting. Browsing, search, filters and the basket preview work, but live checkout, order tracking and the admin dashboard require the Netlify Functions and Supabase backend.
