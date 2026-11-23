// Thunderbird ignores chrome/userChrome.css unless this is on.
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);

// Replies go above the quote (reply_on_top=1), so a bottom signature lands under
// the whole quoted thread where nobody scrolls. Put it right under the reply.
// idN are per-profile identity ids (the Gmail identities that carry the signature);
// a fresh profile numbers them differently, so check prefs.js before reusing.
user_pref("mail.identity.id1.sig_bottom", false);
user_pref("mail.identity.id4.sig_bottom", false);
user_pref("mail.identity.id5.sig_bottom", false);
