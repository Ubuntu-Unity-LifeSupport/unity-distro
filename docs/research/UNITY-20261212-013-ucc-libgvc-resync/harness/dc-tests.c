/*
 * Feed gvc-mixer-control.c with synthetic PulseAudio card and sink data.
 * PipeWire 1.6 keeps the sink index on a Bluetooth profile switch and
 * changes only the port. No sound server and no device is used.
 *
 * Build: see test-port-switch.sh.
 */
#include "gvc-mixer-control.c"

#define BT_CARD 374
#define BT_SINK 9
#define PCI_CARD 50
#define PCI_SINK 60

static guint last_active_output;
static guint n_warnings;

static void
on_active_output (GvcMixerControl *control, guint id, gpointer data)
{
        last_active_output = id;
}

static void
count_warnings (const gchar *domain, GLogLevelFlags level,
                const gchar *message, gpointer data)
{
        if (level & G_LOG_LEVEL_WARNING)
                n_warnings++;
        g_log_default_handler (domain, level, message, data);
}

static pa_card_profile_info2 *
profile2 (const char *name, guint n_sinks, guint n_sources)
{
        pa_card_profile_info2 *p = g_new0 (pa_card_profile_info2, 1);

        p->name = name;
        p->description = name;
        p->n_sinks = n_sinks;
        p->n_sources = n_sources;
        p->priority = 1;
        p->available = 1;
        return p;
}

static pa_card_port_info *
card_port (const char *name, const char *description, int direction,
           pa_card_profile_info2 *profile)
{
        pa_card_port_info *p = g_new0 (pa_card_port_info, 1);

        p->name = name;
        p->description = description;
        p->available = PA_PORT_AVAILABLE_YES;
        p->proplist = pa_proplist_new ();
        p->direction = direction;
        p->n_profiles = 1;
        p->profiles2 = g_new0 (pa_card_profile_info2 *, 2);
        p->profiles2[0] = profile;
        /* determine_profiles_for_port() reads the deprecated array. */
        p->profiles = (pa_card_profile_info **) p->profiles2;
        return p;
}

static void
add_card (GvcMixerControl *control, guint index, const char *name,
          pa_card_profile_info2 **profiles, guint n_profiles,
          pa_card_port_info **ports, guint n_ports)
{
        pa_card_info info = { 0 };
        pa_card_profile_info *old = g_new0 (pa_card_profile_info, n_profiles);
        guint i;

        for (i = 0; i < n_profiles; i++) {
                old[i].name = profiles[i]->name;
                old[i].description = profiles[i]->description;
                old[i].n_sinks = profiles[i]->n_sinks;
                old[i].n_sources = profiles[i]->n_sources;
                old[i].priority = profiles[i]->priority;
        }
        info.index = index;
        info.name = name;
        info.driver = "test";
        info.n_profiles = n_profiles;
        info.profiles = old;
        info.active_profile = &old[0];
        info.profiles2 = profiles;
        info.active_profile2 = profiles[0];
        info.proplist = pa_proplist_new ();
        pa_proplist_sets (info.proplist, "device.description", name);
        info.n_ports = n_ports;
        info.ports = ports;
        update_card (control, &info);
        pa_proplist_free (info.proplist);
}

/* Send one sink update with the given port list and active port. */
static void
send_sink (GvcMixerControl *control, guint index, guint card,
           const char *name, gboolean bluetooth,
           const char **port_names, guint n_ports, const char *active)
{
        pa_sink_info info = { 0 };
        pa_sink_port_info **ports = g_new0 (pa_sink_port_info *, n_ports + 1);
        guint i;

        for (i = 0; i < n_ports; i++) {
                ports[i] = g_new0 (pa_sink_port_info, 1);
                ports[i]->name = port_names[i];
                ports[i]->description = port_names[i];
                ports[i]->available = PA_PORT_AVAILABLE_YES;
                if (g_strcmp0 (port_names[i], active) == 0)
                        info.active_port = ports[i];
        }
        info.name = name;
        info.index = index;
        info.description = name;
        info.card = card;
        info.n_ports = n_ports;
        info.ports = ports;
        pa_channel_map_init_stereo (&info.channel_map);
        pa_cvolume_set (&info.volume, 2, PA_VOLUME_NORM);
        info.base_volume = PA_VOLUME_NORM;
        info.proplist = pa_proplist_new ();
        if (bluetooth)
                pa_proplist_sets (info.proplist, "device.bus", "bluetooth");
        update_sink (control, &info);
        pa_proplist_free (info.proplist);
        for (i = 0; i < n_ports; i++)
                g_free (ports[i]);
        g_free (ports);
}

static void
send_source (GvcMixerControl *control, guint index, guint card,
             const char *name, const char **port_names, guint n_ports,
             const char *active)
{
        pa_source_info info = { 0 };
        pa_source_port_info **ports = g_new0 (pa_source_port_info *, n_ports + 1);
        guint i;

        for (i = 0; i < n_ports; i++) {
                ports[i] = g_new0 (pa_source_port_info, 1);
                ports[i]->name = port_names[i];
                ports[i]->description = port_names[i];
                ports[i]->available = PA_PORT_AVAILABLE_YES;
                if (g_strcmp0 (port_names[i], active) == 0)
                        info.active_port = ports[i];
        }
        info.name = name;
        info.index = index;
        info.description = name;
        info.card = card;
        info.monitor_of_sink = PA_INVALID_INDEX;
        info.n_ports = n_ports;
        info.ports = ports;
        pa_channel_map_init_mono (&info.channel_map);
        pa_cvolume_set (&info.volume, 1, PA_VOLUME_NORM);
        info.base_volume = PA_VOLUME_NORM;
        info.proplist = pa_proplist_new ();
        pa_proplist_sets (info.proplist, "device.bus", "bluetooth");
        update_source (control, &info);
        pa_proplist_free (info.proplist);
        for (i = 0; i < n_ports; i++)
                g_free (ports[i]);
        g_free (ports);
}

static GvcMixerUIDevice *
output_for_port (GvcMixerControl *control, const char *port)
{
        GList *devices = g_hash_table_get_values (control->priv->ui_outputs);
        GvcMixerUIDevice *found = NULL;
        GList *d;

        for (d = devices; d != NULL; d = d->next) {
                if (g_strcmp0 (gvc_mixer_ui_device_get_port (d->data), port) == 0)
                        found = d->data;
        }
        g_list_free (devices);
        g_assert_nonnull (found);
        return found;
}

static GvcMixerStream *
sink_for_index (GvcMixerControl *control, guint index)
{
        GvcMixerStream *sink;

        sink = g_hash_table_lookup (control->priv->sinks, GUINT_TO_POINTER (index));
        g_assert_nonnull (sink);
        return sink;
}

static GvcMixerControl *
new_control (void)
{
        GvcMixerControl *control = gvc_mixer_control_new ("test");

        g_signal_connect (control, "active-output-update",
                          G_CALLBACK (on_active_output), NULL);
        last_active_output = 0;
        n_warnings = 0;
        return control;
}

static void
assert_active (GvcMixerControl *control, GvcMixerStream *sink,
               GvcMixerUIDevice *expected)
{
        GvcMixerUIDevice *found;

        found = gvc_mixer_control_lookup_device_from_stream (control, sink);
        g_assert_true (found == expected);
        g_assert_cmpuint (last_active_output, ==,
                          gvc_mixer_ui_device_get_id (expected));
}

static GvcMixerControl *
bt_setup (void)
{
        GvcMixerControl *control = new_control ();
        pa_card_profile_info2 *profiles[] = {
                profile2 ("a2dp-sink", 1, 0),
                profile2 ("headset-head-unit", 1, 1),
        };
        pa_card_port_info *ports[] = {
                card_port ("headset-output", "Headphones",
                           PA_DIRECTION_OUTPUT, profiles[0]),
                card_port ("headset-hf-output", "Handsfree",
                           PA_DIRECTION_OUTPUT, profiles[1]),
                card_port ("headset-input", "Handsfree",
                           PA_DIRECTION_INPUT, profiles[1]),
        };

        add_card (control, BT_CARD, "bluez_card.test", profiles, 2, ports, 3);
        return control;
}

static void
test_bt_port_switch (void)
{
        GvcMixerControl *control = bt_setup ();
        const char *a2dp[] = { "headset-output" };
        const char *hfp[] = { "headset-hf-output" };
        GvcMixerUIDevice *headphones, *handsfree;
        GvcMixerStream *sink;

        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE,
                   a2dp, 1, "headset-output");
        update_default_sink_from_name (control, "bluez_output.test");
        sink = sink_for_index (control, BT_SINK);
        headphones = output_for_port (control, "headset-output");
        handsfree = output_for_port (control, "headset-hf-output");
        assert_active (control, sink, headphones);

        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE,
                   hfp, 1, "headset-hf-output");
        assert_active (control, sink, handsfree);
        g_assert_cmpint (gvc_mixer_ui_device_get_stream_id (headphones), ==,
                         GVC_MIXER_UI_DEVICE_INVALID);

        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE,
                   a2dp, 1, "headset-output");
        assert_active (control, sink, headphones);
        g_assert_cmpint (gvc_mixer_ui_device_get_stream_id (handsfree), ==,
                         GVC_MIXER_UI_DEVICE_INVALID);
        g_test_message ("warnings: %u", n_warnings);
}

static void
test_bt_ports_arrive_late (void)
{
        GvcMixerControl *control = bt_setup ();
        const char *a2dp[] = { "headset-output" };
        GvcMixerStream *sink;

        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE,
                   NULL, 0, NULL);
        update_default_sink_from_name (control, "bluez_output.test");
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE,
                   a2dp, 1, "headset-output");
        sink = sink_for_index (control, BT_SINK);
        assert_active (control, sink, output_for_port (control, "headset-output"));
        g_test_message ("warnings: %u", n_warnings);
}

static void
test_pci_port_switch (void)
{
        GvcMixerControl *control = new_control ();
        pa_card_profile_info2 *profiles[] = {
                profile2 ("output:analog-stereo", 1, 0),
        };
        pa_card_port_info *ports[] = {
                card_port ("analog-output-speaker", "Speakers",
                           PA_DIRECTION_OUTPUT, profiles[0]),
                card_port ("analog-output-headphones", "Headphones",
                           PA_DIRECTION_OUTPUT, profiles[0]),
        };
        const char *both[] = { "analog-output-speaker", "analog-output-headphones" };
        GvcMixerUIDevice *speakers, *headphones;
        GvcMixerStream *sink;

        add_card (control, PCI_CARD, "alsa_card.test", profiles, 1, ports, 2);
        send_sink (control, PCI_SINK, PCI_CARD, "alsa_output.test", FALSE,
                   both, 2, "analog-output-speaker");
        update_default_sink_from_name (control, "alsa_output.test");
        sink = sink_for_index (control, PCI_SINK);
        speakers = output_for_port (control, "analog-output-speaker");
        headphones = output_for_port (control, "analog-output-headphones");
        assert_active (control, sink, speakers);

        send_sink (control, PCI_SINK, PCI_CARD, "alsa_output.test", FALSE,
                   both, 2, "analog-output-headphones");
        assert_active (control, sink, headphones);
        /* Both ports stay on the same sink, so both devices keep it. */
        g_assert_cmpint (gvc_mixer_ui_device_get_stream_id (speakers), ==,
                         (gint) gvc_mixer_stream_get_id (sink));
        g_assert_cmpint (gvc_mixer_ui_device_get_stream_id (headphones), ==,
                         (gint) gvc_mixer_stream_get_id (sink));
        g_test_message ("warnings: %u", n_warnings);
}

static void
test_bt_ports_lost (void)
{
        GvcMixerControl *control = bt_setup ();
        const char *a2dp[] = { "headset-output" };
        GvcMixerUIDevice *headphones;
        GvcMixerStream *sink;

        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE,
                   a2dp, 1, "headset-output");
        update_default_sink_from_name (control, "bluez_output.test");
        sink = sink_for_index (control, BT_SINK);
        headphones = output_for_port (control, "headset-output");
        assert_active (control, sink, headphones);

        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE,
                   NULL, 0, NULL);
        g_assert_cmpint (gvc_mixer_ui_device_get_stream_id (headphones), ==,
                         GVC_MIXER_UI_DEVICE_INVALID);
        g_assert_null (gvc_mixer_control_lookup_device_from_stream (control, sink));

        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE,
                   a2dp, 1, "headset-output");
        assert_active (control, sink, headphones);
}

static void
test_network_sink (void)
{
        GvcMixerControl *control = new_control ();

        send_sink (control, 70, PA_INVALID_INDEX, "tunnel.test", FALSE,
                   NULL, 0, NULL);
        send_sink (control, 70, PA_INVALID_INDEX, "tunnel.test", FALSE,
                   NULL, 0, NULL);
        g_assert_cmpuint (g_hash_table_size (control->priv->ui_outputs), ==, 1);
        update_default_sink_from_name (control, "tunnel.test");
        assert_active (control, sink_for_index (control, 70),
                       g_hash_table_get_values (control->priv->ui_outputs)->data);
}

static void
test_network_and_bt (void)
{
        GvcMixerControl *control = bt_setup ();
        const char *a2dp[] = { "headset-output" };
        const char *hfp[] = { "headset-hf-output" };

        send_sink (control, 70, PA_INVALID_INDEX, "tunnel.test", FALSE,
                   NULL, 0, NULL);
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE,
                   a2dp, 1, "headset-output");
        update_default_sink_from_name (control, "bluez_output.test");
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE,
                   hfp, 1, "headset-hf-output");
        assert_active (control, sink_for_index (control, BT_SINK),
                       output_for_port (control, "headset-hf-output"));
}

static void
test_bt_source_late_ports (void)
{
        GvcMixerControl *control = bt_setup ();
        const char *mic[] = { "headset-input" };
        GvcMixerStream *source;
        GvcMixerUIDevice *input = NULL;
        GList *devices, *d;

        send_source (control, 12, BT_CARD, "bluez_input.test", NULL, 0, NULL);
        update_default_source_from_name (control, "bluez_input.test");
        send_source (control, 12, BT_CARD, "bluez_input.test", mic, 1, "headset-input");
        source = g_hash_table_lookup (control->priv->sources, GUINT_TO_POINTER (12));
        g_assert_nonnull (source);
        devices = g_hash_table_get_values (control->priv->ui_inputs);
        for (d = devices; d != NULL; d = d->next)
                if (g_strcmp0 (gvc_mixer_ui_device_get_port (d->data), "headset-input") == 0)
                        input = d->data;
        g_list_free (devices);
        g_assert_nonnull (input);
        g_assert_true (gvc_mixer_control_lookup_device_from_stream (control, source) == input);
}

static guint n_out_added;
static void on_out_added (GvcMixerControl *c, guint id, gpointer d) { n_out_added++; }

static GvcMixerControl *
bt_portless_card (void)
{
        GvcMixerControl *control = new_control ();
        pa_card_profile_info2 *profiles[] = { profile2 ("a2dp-sink", 1, 0), profile2 ("headset-head-unit", 1, 1) };
        g_signal_connect (control, "output-added", G_CALLBACK (on_out_added), NULL);
        n_out_added = 0;
        add_card (control, BT_CARD, "bluez_card.test", profiles, 2, NULL, 0);
        return control;
}

static gint
bound_outputs (GvcMixerControl *control, guint stream_id)
{
        GList *l = g_hash_table_get_values (control->priv->ui_outputs), *d;
        gint n = 0;
        for (d = l; d; d = d->next)
                if (gvc_mixer_ui_device_get_stream_id (d->data) == (gint) stream_id) n++;
        g_list_free (l);
        return n;
}

/* X1: portless BT card + portless BT sink (old PA bluez / PW transitional). Base binds the card's UI device. */
static void
x1_portless_card_portless_sink (void)
{
        GvcMixerControl *control = bt_portless_card ();
        guint added_by_card = n_out_added;
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, NULL, 0, NULL);
        update_default_sink_from_name (control, "bluez_output.test");
        g_test_message ("ui_outputs=%u added_by_card=%u added_total=%u bound=%d warnings=%u",
                        g_hash_table_size (control->priv->ui_outputs), added_by_card, n_out_added,
                        bound_outputs (control, gvc_mixer_stream_get_id (sink_for_index (control, BT_SINK))), n_warnings);
        g_assert_cmpint (bound_outputs (control, gvc_mixer_stream_get_id (sink_for_index (control, BT_SINK))), ==, 1);
        g_assert_nonnull (gvc_mixer_control_lookup_device_from_stream (control, sink_for_index (control, BT_SINK)));
}

/* X2r: as X2, but the card update brings the port first, as PulseAudio and PipeWire send it. */
static void
x2r_card_update_brings_port (void)
{
        GvcMixerControl *control = bt_portless_card ();
        pa_card_profile_info2 *profiles[] = { profile2 ("a2dp-sink", 1, 0), profile2 ("headset-head-unit", 1, 1) };
        pa_card_port_info *ports[] = { card_port ("headset-output", "Headphones", PA_DIRECTION_OUTPUT, profiles[0]) };
        const char *a2dp[] = { "headset-output" };
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, NULL, 0, NULL);
        update_default_sink_from_name (control, "bluez_output.test");
        add_card (control, BT_CARD, "bluez_card.test", profiles, 2, ports, 1);
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, a2dp, 1, "headset-output");
        g_test_message ("bound=%d warnings=%u lookup=%p", bound_outputs (control, gvc_mixer_stream_get_id (sink_for_index (control, BT_SINK))), n_warnings,
                        gvc_mixer_control_lookup_device_from_stream (control, sink_for_index (control, BT_SINK)));
        g_assert_cmpint (bound_outputs (control, gvc_mixer_stream_get_id (sink_for_index (control, BT_SINK))), ==, 1);
        g_assert_true (gvc_mixer_control_lookup_device_from_stream (control, sink_for_index (control, BT_SINK)) == output_for_port (control, "headset-output"));
}

/* X2: portless BT card, portless sink, then the sink gets a port (card update cannot add ports in our update_card). */
static void
x2_portless_card_sink_gets_ports (void)
{
        GvcMixerControl *control = bt_portless_card ();
        const char *a2dp[] = { "headset-output" };
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, NULL, 0, NULL);
        update_default_sink_from_name (control, "bluez_output.test");
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, a2dp, 1, "headset-output");
        g_test_message ("bound=%d warnings=%u lookup=%p", bound_outputs (control, gvc_mixer_stream_get_id (sink_for_index (control, BT_SINK))), n_warnings,
                        gvc_mixer_control_lookup_device_from_stream (control, sink_for_index (control, BT_SINK)));
        g_assert_cmpint (bound_outputs (control, gvc_mixer_stream_get_id (sink_for_index (control, BT_SINK))), >=, 1);
}

/* X3: BT card with A2DP ports only; HFP port appears later on card and sink (10a3c0a scenario). Default source port switch. */
static void
x3_source_port_without_ui_device (void)
{
        GvcMixerControl *control = bt_setup ();
        const char *mic[] = { "headset-input" };
        const char *other[] = { "headset-input-new" };
        send_source (control, 12, BT_CARD, "bluez_input.test", mic, 1, "headset-input");
        update_default_source_from_name (control, "bluez_input.test");
        send_source (control, 12, BT_CARD, "bluez_input.test", other, 1, "headset-input-new");
        g_test_message ("warnings=%u", n_warnings);
}

/* X3b: same for the sink. */
static void
x3b_sink_port_without_ui_device (void)
{
        GvcMixerControl *control = bt_setup ();
        const char *a2dp[] = { "headset-output" };
        const char *other[] = { "headset-output-new" };
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, a2dp, 1, "headset-output");
        update_default_sink_from_name (control, "bluez_output.test");
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, other, 1, "headset-output-new");
        g_test_message ("warnings=%u lookup=%p", n_warnings,
                        gvc_mixer_control_lookup_device_from_stream (control, sink_for_index (control, BT_SINK)));
}

/* X4: BT sink with two ports, the first one active. */
static void
x4_bt_two_ports (void)
{
        GvcMixerControl *control = bt_setup ();
        const char *both[] = { "headset-output", "headset-hf-output" };
        GvcMixerStream *sink;
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, both, 2, "headset-output");
        update_default_sink_from_name (control, "bluez_output.test");
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, both, 2, "headset-output");
        sink = sink_for_index (control, BT_SINK);
        g_test_message ("bound=%d", bound_outputs (control, gvc_mixer_stream_get_id (sink_for_index (control, BT_SINK))));
        assert_active (control, sink, output_for_port (control, "headset-output"));
}

/* X5: PulseAudio-style BT profile switch: old sink removed, new sink with new index. */
static void
x5_pa_bt_profile_switch (void)
{
        GvcMixerControl *control = bt_setup ();
        const char *a2dp[] = { "headset-output" };
        const char *hfp[] = { "headset-hf-output" };
        send_sink (control, BT_SINK, BT_CARD, "bluez_sink.test.a2dp_sink", TRUE, a2dp, 1, "headset-output");
        update_default_sink_from_name (control, "bluez_sink.test.a2dp_sink");
        remove_sink (control, BT_SINK);
        send_sink (control, BT_SINK + 1, BT_CARD, "bluez_sink.test.headset_head_unit", TRUE, hfp, 1, "headset-hf-output");
        update_default_sink_from_name (control, "bluez_sink.test.headset_head_unit");
        assert_active (control, sink_for_index (control, BT_SINK + 1), output_for_port (control, "headset-hf-output"));
        g_assert_cmpint (gvc_mixer_ui_device_get_stream_id (output_for_port (control, "headset-output")), ==, GVC_MIXER_UI_DEVICE_INVALID);
        g_test_message ("warnings=%u", n_warnings);
}

/* X6: PulseAudio wired: repeated identical sink updates (volume), then HDMI profile switch with new sink index. */
static void
x6_pa_wired_and_hdmi (void)
{
        GvcMixerControl *control = new_control ();
        pa_card_profile_info2 *profiles[] = { profile2 ("output:analog-stereo", 1, 0), profile2 ("output:hdmi-stereo", 1, 0) };
        pa_card_port_info *ports[] = {
                card_port ("analog-output-speaker", "Speakers", PA_DIRECTION_OUTPUT, profiles[0]),
                card_port ("analog-output-headphones", "Headphones", PA_DIRECTION_OUTPUT, profiles[0]),
                card_port ("hdmi-output-0", "HDMI", PA_DIRECTION_OUTPUT, profiles[1]),
        };
        const char *both[] = { "analog-output-speaker", "analog-output-headphones" };
        const char *hdmi[] = { "hdmi-output-0" };
        GvcMixerStream *sink;
        int i;
        add_card (control, PCI_CARD, "alsa_card.test", profiles, 2, ports, 3);
        send_sink (control, PCI_SINK, PCI_CARD, "alsa_output.analog", FALSE, both, 2, "analog-output-speaker");
        update_default_sink_from_name (control, "alsa_output.analog");
        for (i = 0; i < 50; i++)
                send_sink (control, PCI_SINK, PCI_CARD, "alsa_output.analog", FALSE, both, 2, "analog-output-speaker");
        sink = sink_for_index (control, PCI_SINK);
        assert_active (control, sink, output_for_port (control, "analog-output-speaker"));
        g_assert_cmpint (bound_outputs (control, gvc_mixer_stream_get_id (sink_for_index (control, PCI_SINK))), ==, 2);
        remove_sink (control, PCI_SINK);
        send_sink (control, PCI_SINK + 1, PCI_CARD, "alsa_output.hdmi", FALSE, hdmi, 1, "hdmi-output-0");
        update_default_sink_from_name (control, "alsa_output.hdmi");
        assert_active (control, sink_for_index (control, PCI_SINK + 1), output_for_port (control, "hdmi-output-0"));
        g_assert_cmpint (gvc_mixer_ui_device_get_stream_id (output_for_port (control, "analog-output-speaker")), ==, GVC_MIXER_UI_DEVICE_INVALID);
        g_test_message ("warnings=%u", n_warnings);
}


static void
x4b_bt_two_ports_second_active (void)
{
        GvcMixerControl *control = bt_setup ();
        const char *both[] = { "headset-output", "headset-hf-output" };
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, both, 2, "headset-hf-output");
        update_default_sink_from_name (control, "bluez_output.test");
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, both, 2, "headset-hf-output");
        assert_active (control, sink_for_index (control, BT_SINK), output_for_port (control, "headset-hf-output"));
}


/* X4c: as X4b, but the card's active profile is the one that owns the active port (headset-head-unit). */
static void
x4c_bt_two_ports_second_active_consistent_profile (void)
{
        GvcMixerControl *control = new_control ();
        pa_card_profile_info2 *profiles[] = { profile2 ("headset-head-unit", 1, 1), profile2 ("a2dp-sink", 1, 0) };
        pa_card_port_info *ports[] = {
                card_port ("headset-output", "Headphones", PA_DIRECTION_OUTPUT, profiles[1]),
                card_port ("headset-hf-output", "Handsfree", PA_DIRECTION_OUTPUT, profiles[0]),
                card_port ("headset-input", "Handsfree", PA_DIRECTION_INPUT, profiles[0]),
        };
        const char *both[] = { "headset-output", "headset-hf-output" };
        add_card (control, BT_CARD, "bluez_card.test", profiles, 2, ports, 3);
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, both, 2, "headset-hf-output");
        update_default_sink_from_name (control, "bluez_output.test");
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, both, 2, "headset-hf-output");
        g_test_message ("bound=%d", bound_outputs (control, gvc_mixer_stream_get_id (sink_for_index (control, BT_SINK))));
        assert_active (control, sink_for_index (control, BT_SINK), output_for_port (control, "headset-hf-output"));
}

/* X4d: one-port sink per profile, as PulseAudio and PipeWire send it: headset-head-unit sink carries only headset-hf-output. */
static void
x4d_bt_hfp_sink_one_port (void)
{
        GvcMixerControl *control = new_control ();
        pa_card_profile_info2 *profiles[] = { profile2 ("headset-head-unit", 1, 1), profile2 ("a2dp-sink", 1, 0) };
        pa_card_port_info *ports[] = {
                card_port ("headset-output", "Headphones", PA_DIRECTION_OUTPUT, profiles[1]),
                card_port ("headset-hf-output", "Handsfree", PA_DIRECTION_OUTPUT, profiles[0]),
                card_port ("headset-input", "Handsfree", PA_DIRECTION_INPUT, profiles[0]),
        };
        const char *hf[] = { "headset-hf-output" };
        add_card (control, BT_CARD, "bluez_card.test", profiles, 2, ports, 3);
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, hf, 1, "headset-hf-output");
        update_default_sink_from_name (control, "bluez_output.test");
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, hf, 1, "headset-hf-output");
        assert_active (control, sink_for_index (control, BT_SINK), output_for_port (control, "headset-hf-output"));
}

static void
x1b_portless_card_portless_sink_update (void)
{
        GvcMixerControl *control = bt_portless_card ();
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, NULL, 0, NULL);
        update_default_sink_from_name (control, "bluez_output.test");
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, NULL, 0, NULL);
        g_assert_cmpint (bound_outputs (control, gvc_mixer_stream_get_id (sink_for_index (control, BT_SINK))), ==, 1);
        g_assert_nonnull (gvc_mixer_control_lookup_device_from_stream (control, sink_for_index (control, BT_SINK)));
}

static guint n_out_removed, n_in_removed;
static void on_out_removed (GvcMixerControl *c, guint id, gpointer d) { n_out_removed++; }
static void on_in_removed (GvcMixerControl *c, guint id, gpointer d) { n_in_removed++; }

/* No UI device may be left without a card and without a stream: change_output/change_input on it aborts. */
static void
assert_no_orphan_devices (GvcMixerControl *control)
{
        GList *l = g_list_concat (g_hash_table_get_values (control->priv->ui_outputs),
                                  g_hash_table_get_values (control->priv->ui_inputs)), *d;
        for (d = l; d; d = d->next) {
                GvcMixerCard *card;
                guint stream_id;
                g_object_get (d->data, "card", &card, "stream-id", &stream_id, NULL);
                g_test_message ("device %u '%s' card=%p stream=%u", gvc_mixer_ui_device_get_id (d->data),
                                gvc_mixer_ui_device_get_description (d->data), card, stream_id);
                g_assert_true (card != NULL || gvc_mixer_control_get_stream_from_device (control, d->data) != NULL);
        }
        g_list_free (l);
}

/* X7: X1, then the card gains a port while the sink stays portless (sink update follows). */
static void
x7_card_gains_ports_sink_stays_portless (void)
{
        GvcMixerControl *control = bt_portless_card ();
        pa_card_profile_info2 *profiles[] = { profile2 ("a2dp-sink", 1, 0), profile2 ("headset-head-unit", 1, 1) };
        pa_card_port_info *ports[] = { card_port ("headset-output", "Headphones", PA_DIRECTION_OUTPUT, profiles[0]) };
        g_signal_connect (control, "output-removed", G_CALLBACK (on_out_removed), NULL);
        n_out_removed = 0;
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, NULL, 0, NULL);
        update_default_sink_from_name (control, "bluez_output.test");
        g_assert_cmpint (bound_outputs (control, gvc_mixer_stream_get_id (sink_for_index (control, BT_SINK))), ==, 1);
        add_card (control, BT_CARD, "bluez_card.test", profiles, 2, ports, 1);
        assert_no_orphan_devices (control);
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, NULL, 0, NULL);
        g_test_message ("removed=%u outputs=%u bound=%d", n_out_removed, g_hash_table_size (control->priv->ui_outputs),
                        bound_outputs (control, gvc_mixer_stream_get_id (sink_for_index (control, BT_SINK))));
        g_assert_cmpuint (n_out_removed, ==, 1);
        g_assert_cmpint (bound_outputs (control, gvc_mixer_stream_get_id (sink_for_index (control, BT_SINK))), ==, 0);
        assert_no_orphan_devices (control);
}

/* X7b: input side: portless BT source on a portless card, then card and source gain a port. */
static void
x7b_source_portless_then_ports (void)
{
        GvcMixerControl *control = bt_portless_card ();
        pa_card_profile_info2 *profiles[] = { profile2 ("headset-head-unit", 1, 1), profile2 ("a2dp-sink", 1, 0) };
        pa_card_port_info *ports[] = { card_port ("headset-input", "Headset", PA_DIRECTION_INPUT, profiles[0]) };
        const char *in[] = { "headset-input" };
        GList *l, *d;
        gint bound = 0;
        GvcMixerStream *source;
        g_signal_connect (control, "input-removed", G_CALLBACK (on_in_removed), NULL);
        n_in_removed = 0;
        send_source (control, 20, BT_CARD, "bluez_input.test", NULL, 0, NULL);
        source = g_hash_table_lookup (control->priv->sources, GUINT_TO_POINTER (20));
        g_assert_nonnull (gvc_mixer_control_lookup_device_from_stream (control, source));
        add_card (control, BT_CARD, "bluez_card.test", profiles, 2, ports, 1);
        send_source (control, 20, BT_CARD, "bluez_input.test", in, 1, "headset-input");
        l = g_hash_table_get_values (control->priv->ui_inputs);
        for (d = l; d; d = d->next)
                if (gvc_mixer_ui_device_get_stream_id (d->data) == gvc_mixer_stream_get_id (source)) bound++;
        g_list_free (l);
        g_test_message ("in_removed=%u bound=%d", n_in_removed, bound);
        g_assert_cmpuint (n_in_removed, ==, 1);
        g_assert_cmpint (bound, ==, 1);
        g_assert_cmpstr (gvc_mixer_ui_device_get_port (gvc_mixer_control_lookup_device_from_stream (control, source)), ==, "headset-input");
        assert_no_orphan_devices (control);
}

/* X8: X1, then the device goes away (sink removed, then card removed). */
static void
x8_portless_card_removed (void)
{
        GvcMixerControl *control = bt_portless_card ();
        guint id;
        g_signal_connect (control, "output-removed", G_CALLBACK (on_out_removed), NULL);
        n_out_removed = 0;
        send_sink (control, BT_SINK, BT_CARD, "bluez_output.test", TRUE, NULL, 0, NULL);
        update_default_sink_from_name (control, "bluez_output.test");
        id = gvc_mixer_stream_get_id (sink_for_index (control, BT_SINK));
        remove_sink (control, BT_SINK);
        remove_card (control, BT_CARD);
        g_test_message ("removed=%u outputs=%u", n_out_removed, g_hash_table_size (control->priv->ui_outputs));
        g_assert_cmpuint (n_out_removed, ==, 1);
        g_assert_cmpint (bound_outputs (control, id), ==, 0);
}

static void
run_in_subprocess (gconstpointer data)
{
        g_test_trap_subprocess (g_strconcat ((const char *) data, "/subprocess", NULL), 0,
                                G_TEST_SUBPROCESS_INHERIT_STDOUT | G_TEST_SUBPROCESS_INHERIT_STDERR);
        g_test_trap_assert_passed ();
}

#define ADD(p, f) g_test_add_func (p "/subprocess", f); g_test_add_data_func (p, p, run_in_subprocess)
int
main (int argc, char **argv)
{
        g_test_init (&argc, &argv, NULL);
        g_test_set_nonfatal_assertions ();
        g_log_set_always_fatal (G_LOG_FATAL_MASK | G_LOG_LEVEL_CRITICAL);
        g_log_set_handler ("sound-cc-panel", G_LOG_LEVEL_WARNING | G_LOG_LEVEL_MESSAGE, count_warnings, NULL);
        ADD ("/dc/x1-portless-card-portless-sink", x1_portless_card_portless_sink);
        ADD ("/dc/x1b-portless-card-portless-sink-update", x1b_portless_card_portless_sink_update);
        ADD ("/dc/x2-portless-card-sink-gets-ports", x2_portless_card_sink_gets_ports);
        ADD ("/dc/x2r-card-update-brings-port", x2r_card_update_brings_port);
        ADD ("/dc/x3-source-port-without-ui-device", x3_source_port_without_ui_device);
        ADD ("/dc/x3b-sink-port-without-ui-device", x3b_sink_port_without_ui_device);
        ADD ("/dc/x4-bt-two-ports", x4_bt_two_ports);
        ADD ("/dc/x4b-bt-two-ports-second-active", x4b_bt_two_ports_second_active);
        ADD ("/dc/x4c-bt-two-ports-second-active-consistent-profile", x4c_bt_two_ports_second_active_consistent_profile);
        ADD ("/dc/x4d-bt-hfp-sink-one-port", x4d_bt_hfp_sink_one_port);
        ADD ("/dc/x5-pa-bt-profile-switch", x5_pa_bt_profile_switch);
        ADD ("/dc/x6-pa-wired-and-hdmi", x6_pa_wired_and_hdmi);
        return g_test_run ();
}
