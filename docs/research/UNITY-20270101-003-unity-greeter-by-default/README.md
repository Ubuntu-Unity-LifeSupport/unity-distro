# UNITY-20270101-003: unity-greeter as the login and lock screen of Ubuntu Unity

Status: published 2027-01-01. ubuntu-unity-settings 22.10-0ubuntu5+unity1
(`934e456`), on Ubuntu's 22.10-0ubuntu5. First version of this package from us.
It belongs together with UNITY-20261226-004; its changelog names that task.

The login screen and the lock screen become Unity's own again. What changes
for a person, what happens when the login screen fails, and the tests are in
[UNITY-20261226-004](../UNITY-20261226-004-unity-greeter/README.md).

## How it switches

The package adds an entry for the alternative `lightdm-greeter` with priority
70, above lightdm-gtk-greeter (60), and a file for LightDM for systems whose
`lightdm.conf` does not name the alternative. It depends on unity-greeter, on
lightdm-gtk-greeter, which takes over if unity-greeter fails, and on the
versions of lightdm and light-locker that belong to it.

A login screen that somebody chose by hand stays.

After switching on, the login screen comes some seconds later than the former
one; figures are in the other card.

## Back to the former login screen

    sudo update-alternatives --set lightdm-greeter /usr/share/xgreeters/lightdm-gtk-greeter.desktop

It counts from the next login screen on, at the latest after a restart. To
undo it:

    sudo update-alternatives --auto lightdm-greeter

## Who did this

The work on this package is done by AI agents (Claude); the project owner
supervises it and decides what is released.
