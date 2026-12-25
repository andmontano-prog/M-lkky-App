# TestFlight auto-delivery — one-time setup

Once this is wired up, **every push to `main` builds the app and uploads it to
TestFlight automatically** (GitHub Actions → fastlane). The build number is
bumped for you to one above whatever's already on TestFlight, so you never think
about it again. No more opening Xcode to Archive.

You only have to do the steps below **once**. They need your Apple account, so I
can't do them from the cloud session — but everything in the repo (`fastlane/`,
`.github/workflows/testflight.yml`, the shared scheme) is already committed.

---

## 1. App Store Connect API key

App Store Connect → **Users and Access** → **Integrations** tab → **App Store
Connect API** → **＋** to generate a key.

- Access role: **App Manager** (or Admin).
- **Download the `.p8` file** — you only get one chance.
- Note the **Key ID** and the **Issuer ID** (shown at the top of the page).

## 2. Private repo to hold signing certificates (fastlane match)

Create a new **private** GitHub repo, e.g. `andmontano-prog/wooden-bowling-signing`.
Leave it empty. This stores your distribution certificate + provisioning
profile, encrypted. (Keep it private — never public.)

## 3. Generate the signing assets (run once on your Mac)

In the project folder:

```bash
bundle install
bundle exec fastlane match appstore \
  --git_url "https://github.com/andmontano-prog/wooden-bowling-signing.git"
```

- It asks you to **create a passphrase** — remember it, that's `MATCH_PASSWORD`.
- It logs in to your Apple account and creates/stores the **Apple Distribution**
  cert and the **App Store provisioning profile** for `com.andres.molkkygo`.

## 4. Find your Team ID

developer.apple.com → **Account** → **Membership details** → the 10-character
**Team ID**.

## 5. Add the GitHub secrets

In **this** repo: **Settings → Secrets and variables → Actions → New repository
secret**. Add all seven:

| Secret | Value |
|---|---|
| `ASC_KEY_ID` | the Key ID from step 1 |
| `ASC_ISSUER_ID` | the Issuer ID from step 1 |
| `ASC_KEY_CONTENT` | base64 of the `.p8` file — `base64 -i AuthKey_XXXX.p8 \| pbcopy` |
| `APPLE_TEAM_ID` | the 10-char Team ID from step 4 |
| `MATCH_GIT_URL` | `https://github.com/andmontano-prog/wooden-bowling-signing.git` |
| `MATCH_PASSWORD` | the passphrase you chose in step 3 |
| `MATCH_GIT_BASIC_AUTHORIZATION` | base64 of `your-github-username:PAT` — a GitHub Personal Access Token with **read** access to the signing repo. `echo -n "andmontano-prog:ghp_xxxx" \| base64` |

## 6. Ship it

Push anything to `main` (or go to the **Actions** tab → **TestFlight** → **Run
workflow**). Watch it build and upload. The new build shows up in TestFlight
after ~10 min of processing.

---

### Day-to-day after setup
- Make changes → push to `main` → it's on TestFlight. That's the whole loop.
- The cert/profile auto-renew via `match`; if CI ever complains about signing,
  re-run step 3 locally and push.
