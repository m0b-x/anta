# Closing sign-ups — the owner's steps

**Status: TO DO, by the owner, once the partner has signed in for the first
time. Written 2026-11-30 from the security review
(`cloud-multi-user-roadmap.md` §14, issue 1). Nothing in the app changes: it
is one switch in the Firebase console.**

## Why

The security rules decide what each account may touch. They do not decide
who may have an account: any Google account that signs in gets a space of
its own with no cap on what it writes, and every account draws on one free
daily quota (50,000 reads, 20,000 writes, 1 GiB). One stranger could use it
up and stop sync and pairing for both of you.

Two things were checked against Google's own pages on 2026-11-30:

- **The "Testing" status of the Google sign-in screen keeps nobody out.**
  Google exempts an app that only signs people in (name, email address,
  profile): "your users do not need to be in the trusted user list". A test
  list is no protection here, and your partner needs no entry on it. This
  answers the first half of P4 in the roadmap.
- **Firebase's own sign-up switch does.** With it off, "end users cannot
  sign up for a new account on the associated project through any of our
  API methods", so a direct call is refused as well as the app. Accounts
  that exist should keep signing in; the pages do not say so in words, and
  the check below proves it.

While ANTA runs on two phones both accounts are known, so the door can be
shut behind them. Until then the exposure is small: the API key a stranger
would need exists only in the two installed apps.

## Before

Both accounts must exist first, or the missing one is locked out too.

1. In ANTA on your partner's phone: drawer → **Sync & sharing** → **Sign in
   with Google**.
2. In the Firebase console → **Authentication** → **Users**: two rows, your
   address and hers. If there are more, look at them before going on.

## The switch

1. Firebase console → project `alexs-note-tracking-app` → **Authentication**
   → **Settings**.
2. Under **User actions**, clear **Enable create (sign-up)**.
3. Leave **Enable delete** ticked: ANTA's "Delete account" needs it.
4. Save.

The labels are the console's as known in late 2026; Google's page says only
"disable user actions from the Firebase Authentication Settings page". If
the console asks to upgrade to "Firebase Authentication with Identity
Platform" first: that is free without a billing account up to 3,000 daily
active users and the app needs no change, but whether the upgrade can be
undone could not be confirmed. Decide at that point; the alternative is to
leave sign-ups open until the public listing.

## Check that it worked

On one phone, with a third Google account at hand (any spare one):

1. Drawer → **Sync & sharing** → **Sign out**.
2. **Sign in with Google** with the third account. Expected: "Sign-in
   failed. Try again.", and no third row under Authentication → Users.
3. Sign in with your own account. Expected: it works and sync resumes.

If step 3 fails, tick **Enable create (sign-up)** again. Nothing is lost:
the phone keeps all its data and sync resumes once you are signed in.

## When to open it again

- **A new account**, for either of you or for a third person: tick the box,
  let them sign in once, clear it again. A new phone with the same Google
  account is the same account and needs nothing.
- **After "Delete account"**: a sign-in afterwards creates a new account,
  so the box must be ticked for that one sign-in.
- **The public listing**: the box goes back on for good, and App Check and
  the paid plan take its place (P1 and P2 of the roadmap).

## While you are there

**Authentication → Sign-in method**: only Google is enabled. The rules
refuse every other sign-in method by themselves (`signedIn()` in
`firestore.rules`, live since 2026-11-30), so this is a second lock, not
the only one.

## Sources

- Firebase, "Users in Firebase projects":
  https://firebase.google.com/docs/auth/users
- Identity Platform, the `Config` reference (`disabledUserSignup`):
  https://docs.cloud.google.com/identity-platform/docs/reference/rest/v2/Config
- Google Cloud console help, "Manage App Audience" (the Testing status and
  its exception): https://support.google.com/cloud/answer/15549945
- Firebase Authentication limits (3,000 daily active users without
  billing): https://firebase.google.com/docs/auth/limits
