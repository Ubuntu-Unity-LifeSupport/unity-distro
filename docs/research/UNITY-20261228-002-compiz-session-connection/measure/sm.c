/* sm.c: a stand-in session manager for UNITY-20261228-002. It accepts XSMP clients through libSM as any session manager does, and simply ends (exit) on SIGUSR1 or after argv[2] seconds.
 * No unusual input. Usage: sm ADDRESS_FILE SECONDS */
#include <X11/ICE/ICElib.h>
#include <X11/ICE/ICEutil.h>
#include <X11/SM/SMlib.h>
#include <poll.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
static volatile sig_atomic_t stop;
static void on_usr1 (int s) { stop = 1; }
static Bool host_auth (char *host) { return True; }
static Status registered (SmsConn c, SmPointer d, char *previous)
{
    char *id = SmsGenerateClientID (c);
    SmsRegisterClientReply (c, id);
    fprintf (stderr, "sm: client registered\n");
    return 1;
}
static void interact_request (SmsConn c, SmPointer d, int t) { SmsInteract (c); }
static void interact_done (SmsConn c, SmPointer d, Bool cancel) {}
static void save_request (SmsConn c, SmPointer d, int t, Bool sh, int st, Bool f, Bool g) {}
static void phase2 (SmsConn c, SmPointer d) { SmsSaveYourselfPhase2 (c); }
static void save_done (SmsConn c, SmPointer d, Bool ok) { fprintf (stderr, "sm: save yourself done\n"); SmsSaveComplete (c); }
static void closed (SmsConn c, SmPointer d, int n, char **r) { fprintf (stderr, "sm: client closed the connection\n"); SmsCleanUp (c); }
static void set_props (SmsConn c, SmPointer d, int n, SmProp **p)
{
    for (int i = 0; i < n; i++)
    {
        if (!strcmp (p[i]->name, SmRestartStyleHint)) fprintf (stderr, "sm: %s = %d\n", p[i]->name, *(unsigned char *) p[i]->vals[0].value);
        else fprintf (stderr, "sm: %s\n", p[i]->name);
        SmFreeProperty (p[i]);
    }
    free (p);
}
static void del_props (SmsConn c, SmPointer d, int n, char **p) {}
static void get_props (SmsConn c, SmPointer d) { SmsReturnProperties (c, 0, NULL); }
static Status new_client (SmsConn c, SmPointer d, unsigned long *mask, SmsCallbacks *cb, char **why)
{
    *mask = SmsRegisterClientProcMask | SmsInteractRequestProcMask | SmsInteractDoneProcMask | SmsSaveYourselfRequestProcMask | SmsSaveYourselfP2RequestProcMask |
            SmsSaveYourselfDoneProcMask | SmsCloseConnectionProcMask | SmsSetPropertiesProcMask | SmsDeletePropertiesProcMask | SmsGetPropertiesProcMask;
    cb->register_client.callback = registered;
    cb->interact_request.callback = interact_request;
    cb->interact_done.callback = interact_done;
    cb->save_yourself_request.callback = save_request;
    cb->save_yourself_phase2_request.callback = phase2;
    cb->save_yourself_done.callback = save_done;
    cb->close_connection.callback = closed;
    cb->set_properties.callback = set_props;
    cb->delete_properties.callback = del_props;
    cb->get_properties.callback = get_props;
    return 1;
}
int main (int argc, char **argv)
{
    char err[256], *ids; IceListenObj *l; int n, i, m = 0; IceConn conns[64]; struct pollfd p[80];
    time_t end = time (NULL) + atoi (argv[2]);
    signal (SIGUSR1, on_usr1); signal (SIGPIPE, SIG_IGN);
    if (!SmsInitialize ("stand-in", "1", new_client, NULL, host_auth, sizeof err, err) || !IceListenForConnections (&n, &l, sizeof err, err)) { fprintf (stderr, "%s\n", err); return 1; }
    for (i = 0; i < n; i++) IceSetHostBasedAuthProc (l[i], host_auth);
    ids = IceComposeNetworkIdList (n, l);
    FILE *f = fopen (argv[1], "w"); fputs (ids, f); fclose (f);
    while (!stop && time (NULL) < end)
    {
        for (i = 0; i < n; i++) { p[i].fd = IceGetListenConnectionNumber (l[i]); p[i].events = POLLIN; }
        for (i = 0; i < m; i++) { p[n + i].fd = IceConnectionNumber (conns[i]); p[n + i].events = POLLIN; }
        if (poll (p, n + m, 200) <= 0) continue;
        for (i = 0; i < m; i++) if (p[n + i].revents && IceProcessMessages (conns[i], NULL, NULL) != IceProcessMessagesSuccess) { fprintf (stderr, "sm: a client is gone\n"); conns[i] = conns[--m]; break; }
        for (i = 0; i < n; i++) if (p[i].revents)
        {
            IceAcceptStatus st; IceConn c = IceAcceptConnection (l[i], &st);
            if (c) { while (IceConnectionStatus (c) == IceConnectPending) IceProcessMessages (c, NULL, NULL); if (IceConnectionStatus (c) == IceConnectAccepted && m < 64) conns[m++] = c; }
        }
    }
    fprintf (stderr, "sm: ends\n"); _exit (0);
}
