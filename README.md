# Italy

A 4-player, 2-team card game (29-style) played from four phones. Static site on GitHub Pages, shared state in Supabase.

Play: https://lightxkiron.github.io/italy/ — the host creates a table and shares the link with the 4-letter table code (`#CODE`).

## One-time setup

1. **Supabase project.** Create a new free project (keep it separate from other projects).
2. **Auth settings** (Authentication):
   - Providers: turn on **Allow anonymous sign-ins**.
   - URL Configuration: set **Site URL** to `https://lightxkiron.github.io/italy/` and add the same URL under Redirect URLs.
3. **Database.** In the SQL editor, run `schema.sql` (creates the `docs` and `hosts` tables, row-level security, Realtime).
4. **Connect the page.** Put the project URL and the **anon (public) key** into `config.js`. Never use the `service_role` key anywhere in this repo.
5. **Enable Pages.** Repo Settings → Pages → Deploy from branch `main`, folder `/ (root)`.
6. **Register the host.** Open the site, tap *Host sign-in*, enter your email, open the emailed link on the same device. Then in the SQL editor run (with your own email):

   ```sql
   insert into hosts(uid) select id from auth.users where email = 'YOUR_EMAIL_HERE';
   ```

   Reload the site: you now see *Create a new table*.

## How it works

- The host's browser runs the rules engine and is the only writer of game state. Players write only their own move and join rows.
- Hands are stored one row per player; the database only lets that player (and the host) read it.
- Asking for the trump is its own step: tap *Ask trump reveal* (no card needed), then play a trump card if you hold one. The revealed card shows large in the middle for 4 s, and a finished trick stays on the table for 2 s with its winner highlighted. Whoever is to move is outlined in gold and whoever holds the call in red. The host's page times both holds, so keep it in the foreground.
- Void trump rule: if neither opponent of the trump setter was dealt a single card of the trump suit (counted from the 13 dealt cards, whatever was played since), the round is dismissed automatically the moment anyone asks for the trump reveal. Nobody has to agree; scores stay, the dealer rotates. If one opponent had at least one trump-suit card, or nobody asks for the reveal, play simply continues.
- Turn the phone sideways for a wider hand: the table and your hand sit on the left, the status, buttons and the last trick on the right. The footer has *Fullscreen + landscape* (Android Chrome); iPhones just rotate.
- Players are anonymous accounts with a display name. Presence (online dots, pause on disconnect) uses Supabase Realtime.
- Free Supabase projects pause after about a week without activity; resume it from the dashboard before game night.

## Practice with bots

On the host's Seats screen every seat has a *Bot (practice)* option, so you can play alone (you in a seat plus three bots, or all four seats as bots and just watch) or mix friends and bots.

- Bots run only in the host's page, so keep it open. They write nothing to the database.
- Bots play fair but sensibly: they use only what a person at the table could know (own hand, cards already played, who failed to follow suit, the bids, the revealed trump) and never look at other hands.
  - They call 7 only with three or more honors, never bid a bonus, and set the trump from their longest suit (stronger honors break ties).
  - Leading: the highest card still unplayed in its suit (so a King only once the Ace is gone), else a low card from a suit no opponent is known to be void in; with the trump revealed they lead a top trump to draw the others out.
  - Following: win as cheaply as possible, play low when a partner is winning safely, and never trump or over-trump a partner. With no card of the led suit they trump an opponent's winning card with the lowest trump that wins (or over-trump minimally), otherwise throw away the cheapest card.
  - They ask for the trump reveal only when an opponent is winning and they hold trump.
- Bots never count as offline, so they cannot pause the game. While a real player is disconnected, bots stand still like everyone else.

## Card animations

Every phone animates the table by comparing the previous state with the new one, so it works the same for the host, players and bots, and needs no database change.

- **Deal:** card backs fly from the dealer's seat to each seat (the first five, then the other eight after the trump is set). Your own cards land in your hand and flip face up.
- **Play:** a played card flies from your hand (or the player's seat) to their spot in the middle.
- **Trick won:** the four cards pause with the winner highlighted, then shrink toward the winner's seat.

The flying copies live outside the part of the page that is redrawn, and the real cards stay hidden until their copy lands. If anything fails the cards simply show. A finished trick is held for 2 s so the whole sequence fits.
