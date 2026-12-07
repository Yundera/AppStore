# Rallly — rationale

## What exception is requested

`auth-default`: the poll invite pages (`/invite/<poll id>`) answer without a login. Everything
else — the dashboard, creating, editing and managing polls, the list of polls — requires
signing in with the box's single sign-on.

## Why it is necessary

A scheduling poll is answered by the people it is sent to, who usually have no account on the
box. Rallly's invite link is the way they respond; gating it would make the app useless for its
one purpose.

## Mitigations

- The invite path is a capability link: the poll id is random, polls are not listed or
  searchable, and a visitor sees only the poll whose link they were given.
- A visitor who answers gets an anonymous participant session that can only vote and comment on
  that poll. Opening `/`, `/polls` or `/new` with it redirects to the login.
- Guest poll creation is off in Rallly's self-hosted build, so no one can create a poll without
  an account.
- Accounts come only from signing in through the box's SSO, so only the box's own users get
  one. `EMAIL_LOGIN_ENABLED=false` alone does not ensure this: in Rallly 4.17 it hides the
  email form and turns off passwords, but the email-code (OTP) endpoints stay live and a
  "sign-in" code creates an account for any address once SMTP is configured. The app's own
  router (`rallly-router`, `in-app-router`) therefore refuses `/api/better-auth/email-otp/*`,
  `/api/better-auth/sign-in/email-otp` and `/api/better-auth/forget-password/email-otp` with
  403. This also refuses the email-code check on event RSVPs and the email-change form. Both
  would mint or move accounts by email, and an SSO account's address belongs to the box's
  provider.

## Alternatives considered

AppShield in front of the whole app would also gate the invite pages, so participants could not
answer. Rallly's own OIDC client against the box's provider (`x-compose-app.oidc`) gives the
same single sign-on for the organiser without that cost.

## Data protection

All state (accounts, polls, votes, comments) is in PostgreSQL under
`/DATA/AppData/rallly/db`. The Rallly container keeps nothing on disk.

