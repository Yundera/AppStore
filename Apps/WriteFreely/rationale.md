# WriteFreely — Rationale

## What exception is requested
Published blogs are readable without a login (`auth-default`, `auth-gate`: a deliberately
public part of an app that otherwise has a mandatory login).

## Why it is necessary
WriteFreely is a publishing platform: a post that only its author can read is not
published. Everything that is not a published blog stays behind WriteFreely's own login,
which is on as shipped: the app's address (`/`) redirects to `/login`, and the editor,
drafts, blog settings, `/me/…` and `/admin` all require the administrator account the
listing creates with WriteFreely's CLI (`user create --admin`) from a generated password.

## Mitigations
The seeded `writefreely.ini` turns everything public off that WriteFreely does not need to
publish, so the owner opts in to each one in **Admin → Settings**:
- `open_registration = false`, and only the admin can issue invites (`user_invites = admin`);
- new blogs are `unlisted` (`default_visibility`), so a blog is found only through its link
  until its owner makes it public; a blog can also be made private (owner only) or
  password-protected;
- the public reader (`local_timeline`), public instance stats and ActivityPub federation
  are off;
- the landing page is replaced by the login (`landing = /login`).

## Alternatives considered
- `private = true` (WriteFreely's "private instance"): every page, published blogs included,
  needs a login. That turns a publishing platform into a private notebook; an owner who wants
  it can still tick it in **Admin → Settings**.
- AppShield in front of the whole app: same effect as a private instance, and readers would
  need an account on the owner's box.

## Data protection
Drafts, unlisted, private and password-protected posts are not served without the
corresponding login or password. All state (database, keys, config) is in
`/DATA/AppData/writefreely/config`.
