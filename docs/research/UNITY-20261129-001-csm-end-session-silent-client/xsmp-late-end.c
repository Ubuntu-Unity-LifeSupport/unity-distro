/*
 * xsmp-late-end - an ordinary XSMP client that saves slowly at the end of the session, for UNITY-20261129-001
 * (keeps END_SESSION open so the terminate latch can be tested while the session manager is still alive).
 *
 * Only libSM's public API, in its normal order: SmcOpenConnection; every SaveYourself is answered with
 * SaveYourselfDone(True). The registration SaveYourself (no shutdown) and the first shutdown SaveYourself (the
 * end-session query) are answered at once; the second shutdown SaveYourself (END_SESSION's save request) is answered
 * DELAY seconds later, as a client writing a large file does. Optionally (mode "interact") the query is answered with
 * an InteractRequest and the granted interaction is held until SIGUSR1, then ended with InteractDone(CANCEL) where
 * CANCEL is the second argument (0 or 1). No X connection, so the client survives the X server going away. Nothing is
 * built by hand on the wire, and the connection is never broken mid-phase. Every event is printed with a timestamp.
 *
 *   cc -o xsmp-late-end xsmp-late-end.c $(pkg-config --cflags --libs sm ice)
 *   ./xsmp-late-end late DELAY | interact CANCEL    (in the session's environment: SESSION_MANAGER set)
 */
#include <X11/ICE/ICElib.h>
#include <X11/SM/SMlib.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static double t0;
static double delay_s;
static int interact_mode, cancel_arg;
static int shutdown_count;
static double done_at = -1;
static volatile sig_atomic_t usr1;
static int interacting;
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

static void on_usr1(int sig)
{
	usr1 = 1;
}

static void interact(SmcConn c, SmPointer data)
{
	say("Interact granted; holding until SIGUSR1");
	interacting = 1;
}

static void save_yourself(SmcConn c, SmPointer data, int save_type, Bool shutdown, int interact_style, Bool fast)
{
	char buf[160];
	snprintf(buf, sizeof buf, "SaveYourself (save_type %d, shutdown %d, interact_style %d, fast %d)", save_type,
		 shutdown, interact_style, fast);
	say(buf);
	if (shutdown)
		shutdown_count++;
	if (shutdown && shutdown_count == 1 && interact_mode && interact_style != SmInteractStyleNone) {
		say("InteractRequest(SmDialogNormal)");
		SmcInteractRequest(c, SmDialogNormal, interact, NULL);
		return;
	}
	if (shutdown && shutdown_count >= 2 && !interact_mode) {
		done_at = now() + delay_s;
		say("saving slowly");
		return;
	}
	say("SaveYourselfDone(True)");
	SmcSaveYourselfDone(c, True);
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
	interact_mode = argc > 1 && strcmp(argv[1], "interact") == 0;
	if (interact_mode)
		cancel_arg = argc > 2 ? atoi(argv[2]) : 1;
	else
		delay_s = argc > 2 ? atof(argv[2]) : 20;
	t0 = now();
	signal(SIGUSR1, on_usr1);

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
		if (done_at > 0 && now() >= done_at) {
			done_at = 0;
			say("SaveYourselfDone(True) (slow save finished)");
			SmcSaveYourselfDone(conn, True);
		}
		if (usr1 && interacting) {
			usr1 = 0;
			interacting = 0;
			say(cancel_arg ? "InteractDone(cancel=True), SaveYourselfDone(True)"
				       : "InteractDone(cancel=False), SaveYourselfDone(True)");
			SmcInteractDone(conn, cancel_arg ? True : False);
			SmcSaveYourselfDone(conn, True);
		}
	}
}
