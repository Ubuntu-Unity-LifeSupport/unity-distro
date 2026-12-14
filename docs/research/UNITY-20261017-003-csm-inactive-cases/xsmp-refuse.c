/*
 * xsmp-refuse - an ordinary XSMP client that does not agree to the end-session query at once, for
 * UNITY-20261017-003 (case 2).
 *
 * Only libSM's public API, in its normal order: SmcOpenConnection; a SaveYourself without shutdown (the one every
 * client gets after registering) is answered at once with SaveYourselfDone(True). The first SaveYourself with
 * shutdown (cinnamon-session's end-session query) is answered SECONDS later:
 *   done-false: with SaveYourselfDone(False), as a client that cannot save does;
 *   interact:   with an InteractRequest, as an editor with unsaved work does; when Interact is granted, the client
 *               "asks its user" for SECONDS2 more (the logout is held meanwhile), then InteractDone(cancel=False) and
 *               SaveYourselfDone(True);
 *   interact-cancel: as interact, but the user "cancels the logout": InteractDone(cancel=True) and
 *               SaveYourselfDone(True), as an editor's "Cancel" button in its save prompt does.
 * Any later SaveYourself is answered at once with True; Die closes the connection. Nothing is built by hand on the
 * wire, and the connection is never broken mid-phase. Every event is printed with a timestamp.
 *
 *   cc -o xsmp-refuse xsmp-refuse.c $(pkg-config --cflags --libs sm ice)
 *   ./xsmp-refuse done-false SECONDS | interact[-cancel] SECONDS SECONDS2   (in the session's environment)
 */
#include <X11/ICE/ICElib.h>
#include <X11/SM/SMlib.h>
#include <poll.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <time.h>

static double t0;
static double delay_s, hold_s;
static double refuse_at = -1, done_at = -1;
static int refused, interact_mode;
static int cancel_mode;
static SmcConn conn;

static double now(void)
{
	struct timespec ts;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	return ts.tv_sec + ts.tv_nsec / 1e9;
}

static void say(const char *what)
{
	printf("%8.2f s  %s\n", now() - t0, what);
	fflush(stdout);
}

static void save_yourself(SmcConn c, SmPointer data, int save_type, Bool shutdown, int interact_style, Bool fast)
{
	char buf[160];
	snprintf(buf, sizeof buf, "SaveYourself (save_type %d, shutdown %d, interact_style %d, fast %d)", save_type,
		 shutdown, interact_style, fast);
	say(buf);
	if (!shutdown || refused) {
		say("SaveYourselfDone(True)");
		SmcSaveYourselfDone(c, True);
		return;
	}
	refuse_at = now() + delay_s;
}

static void interact(SmcConn c, SmPointer data)
{
	say("Interact granted; holding");
	done_at = now() + hold_s;
}

static void die(SmcConn c, SmPointer data)
{
	say("Die");
	SmcCloseConnection(c, 0, NULL);
	exit(0);
}

static void save_complete(SmcConn c, SmPointer data)
{
	say("SaveComplete");
}

static void shutdown_cancelled(SmcConn c, SmPointer data)
{
	say("ShutdownCancelled");
}

int main(int argc, char **argv)
{
	interact_mode = argc > 1 && argv[1][0] == 'i';
	cancel_mode = argc > 1 && strcmp(argv[1], "interact-cancel") == 0;
	delay_s = argc > 2 ? atof(argv[2]) : 0;
	hold_s = argc > 3 ? atof(argv[3]) : 300;
	t0 = now();

	SmcCallbacks cb = {
		.save_yourself = { save_yourself, NULL },
		.die = { die, NULL },
		.save_complete = { save_complete, NULL },
		.shutdown_cancelled = { shutdown_cancelled, NULL },
	};
	char err[256], *id = NULL;
	conn = SmcOpenConnection(NULL, NULL, SmProtoMajor, SmProtoMinor,
					 SmcSaveYourselfProcMask | SmcDieProcMask | SmcSaveCompleteProcMask |
						 SmcShutdownCancelledProcMask,
					 &cb, NULL, &id, sizeof err, err);
	if (conn == NULL) {
		fprintf(stderr, "SmcOpenConnection: %s\n", err);
		return 2;
	}
	printf("%8.2f s  connected, client id %s\n", now() - t0, id ? id : "(none)");
	fflush(stdout);
	IceConn ice = SmcGetIceConnection(conn);

	for (;;) {
		struct pollfd p = { .fd = IceConnectionNumber(ice), .events = POLLIN };
		if (poll(&p, 1, 100) > 0 && IceProcessMessages(ice, NULL, NULL) != IceProcessMessagesSuccess) {
			say("connection closed by the session manager");
			return 0;
		}
		if (refuse_at > 0 && now() >= refuse_at) {
			refuse_at = 0;
			refused = 1;
			if (interact_mode) {
				say("InteractRequest(SmDialogNormal)");
				SmcInteractRequest(conn, SmDialogNormal, interact, NULL);
			} else {
				say("SaveYourselfDone(False)");
				SmcSaveYourselfDone(conn, False);
			}
		}
		if (done_at > 0 && now() >= done_at) {
			done_at = 0;
			say(cancel_mode ? "InteractDone(cancel=True), SaveYourselfDone(True)"
					: "InteractDone(cancel=False), SaveYourselfDone(True)");
			SmcInteractDone(conn, cancel_mode ? True : False);
			SmcSaveYourselfDone(conn, True);
		}
	}
}
