/*
 * Copyright 2019-2025 elementary, Inc. (https://elementary.io)
 * SPDX-License-Identifier: GPL-3.0-or-later
 */

// Apart from the rest so that the tests can build the program's classes with a main of their own
public static int main (string[] args) {
    return new Notifications.Application ().run (args);
}
