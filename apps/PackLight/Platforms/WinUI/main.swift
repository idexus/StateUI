// SPDX-FileCopyrightText: 2026 Paweł Krzywdziński and Contributors
// SPDX-License-Identifier: Apache-2.0

import PackLightUI
import StateUI
import StateUIWinUI

// Name the application to the host, then hand WinUI this thread until the last
// window closes.
PackLightApp.register()
WinUIHost.run()
