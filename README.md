# Global

Global is a worldwide news homepage with regional coverage areas, topic filtering, and a responsive layout for phones, tablets, and desktop browsers.

## Live site

https://geeex10-lgtm.github.io/Global-/

The site is deployed automatically with GitHub Pages from the `main` branch. It includes a web app manifest and offline page caching where supported by the browser.

## Community video and game uploads

The upload form accepts MP4/WebM videos and ZIP archives of games (up to 50 MB). New submissions stay private until a reviewer approves them. Approved videos can be played on the Community uploads page; approved game ZIP files can be downloaded.

### Configure Supabase

1. Create a Supabase project and run `supabase-setup.sql` in its SQL Editor.
2. In `supabase-config.js`, replace the project URL and public anon key with the values from **Project Settings → API**. Never put a Supabase service-role key in this website.
3. Create a reviewer account in Supabase Authentication, then run this query in the SQL Editor using that account's email:

   ```sql
   insert into public.global_upload_admins (user_id)
   select id from auth.users where email = 'reviewer@example.com';
   ```

4. Open `review.html` on the deployed site and sign in to review submissions. Visitors can submit files from `upload.html`; approved files appear on `uploads.html`.

Uploads are anonymous, limited to supported types and 50 MB, and remain private pending review. Anonymous upload endpoints can still attract spam or storage abuse; add server-side CAPTCHA/rate limiting before promoting the uploader widely. The Supabase project owner is responsible for storage quotas and moderation.
