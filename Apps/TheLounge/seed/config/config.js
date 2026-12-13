"use strict";

// The Lounge reads this file over its built-in defaults, so only what differs is here.
// See https://thelounge.chat/docs/configuration for every option.
module.exports = {
	// Private mode: every visitor must sign in with a user account. (LinuxServer's
	// image defaults to public mode, which has no login and keeps nothing.)
	public: false,

	// The Lounge sits behind the platform's reverse proxy: take the client's
	// address from X-Forwarded-For.
	reverseProxy: true,
};
