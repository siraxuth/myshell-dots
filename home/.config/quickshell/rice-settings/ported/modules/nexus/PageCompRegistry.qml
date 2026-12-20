pragma Singleton

import QtQuick
import QtQuick.Layouts
import Shadow.Config
import Shadow.I18n
import qs.ported.components
import qs.ported.services
import qs.ported.modules.nexus.common
import qs.ported.modules.nexus.pages
import qs.ported.modules.nexus.pages.apps
import qs.ported.modules.nexus.pages.audio
import qs.ported.modules.nexus.pages.bluetooth
import qs.ported.modules.nexus.pages.network
import qs.ported.modules.nexus.pages.panels
import qs.ported.modules.nexus.pages.services
import qs.ported.modules.nexus.pages.system
import qs.ported.modules.nexus.pages.wallandstyle
import qs.ported.modules.nexus.pages.panels.taskbar
import qs.ported.modules.nexus.pages.backup as BackupPages

QtObject {
    id: root

    readonly property list<Component> pageComps: [
        // Appearance
        Component {
            // Wallpaper & style
            StackPage {
                Component {
                    WallpaperAndStyle {}
                }
                Component {
                    WallpaperSelect {}
                }
                Component {
                    WallpaperCategory {}
                }
                Component {
                    ColourSelect {}
                }
            }
        },

        // Connectivity
        Component {
            // Network
            StackPage {
                Component {
                    NetworkPage {}
                }
                Component {
                    EthernetDetailPage {}
                }
                Component {
                    AddNetworkPage {}
                }
                Component {
                    NetworkDetailPage {}
                }
                Component {
                    AddVpnPage {}
                }
                Component {
                    AllNetworksPage {}
                }
                Component {
                    SavedNetworksPage {}
                }
            }
        },
        Component {
            // Bluetooth
            StackPage {
                Component {
                    BluetoothPage {}
                }
                Component {
                    BtDeviceInfo {}
                }
                Component {
                    BluetoothPairing {}
                }
            }
        },
        Component {
            // Audio
            StackPage {
                Component {
                    AudioPage {}
                }
                Component {
                    AppVolumes {}
                }
            }
        },
        Component {
            // Connectivity & audio (backup-specific controls)
            StackPage {
                Component {
                    BackupPages.ConnectivityAudioPage {}
                }
            }
        },

        // System
        Component {
            // Updates
            StackPage {
                Component {
                    UpdatesPage {}
                }
            }
        },
        Component {
            // Plugins
            StackPage {
                Component {
                    PluginsPage {}
                }
            }
        },
        Component {
            // Hardware & System
            StackPage {
                Component {
                    BackupPages.HardwareSystemPage {}
                }
                Component {
                    BackupPages.DisplaySettingsPage {}
                }
                Component {
                    BackupPages.EventsPage {}
                }
            }
        },
        Component {
            // Widgets
            StackPage {
                Component {
                    WidgetsPage {}
                }
            }
        },
        Component {
            // Widgets & storage
            StackPage {
                Component {
                    BackupPages.WidgetsStoragePage {}
                }
            }
        },

        // Shell
        Component {
            // Panels
            StackPage {
                Component {
                    PanelsPage {}
                }
                Component {
                    DashboardPanel {}
                }
                Component {
                    TaskbarPanel {}
                }
                Component {
                    LauncherPanel {}
                }
                Component {
                    SidebarPanel {}
                }
                Component {
                    UtilitiesPanel {}
                }

                // Taskbar component sub-pages
                Component {
                    BarWorkspaces {}
                }
                Component {
                    BarActiveWindow {}
                }
                Component {
                    BarTray {}
                }
                Component {
                    BarStatusIcons {}
                }
                Component {
                    BarClock {}
                }
            }
        },
        Component {
            // Apps
            StackPage {
                Component {
                    AppsPage {}
                }
                Component {
                    AllApps {}
                }
                Component {
                    AppInfo {}
                }
            }
        },
        Component {
            // Services
            StackPage {
                Component {
                    ServicesPage {}
                }
                Component {
                    NotificationsPage {}
                }
            }
        },
        Component {
            // Language & region
            StackPage {
                Component {
                    LanguageAndRegion {}
                }
            }
        },
        Component {
            // More shell options
            StackPage {
                Component {
                    BackupPages.BackupExtras {}
                }
            }
        },

        // About
        Component {
            StackPage {
                Component {
                    AboutPage {}
                }
            }
        }
    ]

    readonly property Component placeholderComp: Component {
        PlaceholderComp {}
    }

    component PlaceholderComp: Item {
        property NexusState nState // To avoid the warning from non-existent property

        ColumnLayout {
            anchors.centerIn: parent
            spacing: Tokens.padding.extraSmall

            MaterialIcon {
                Layout.alignment: Qt.AlignHCenter
                text: "handyman"
                color: Colours.palette.m3outlineVariant
                fontStyle: Tokens.font.icon.extraLarge
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: Tr.tr("Page under construction")
                color: Colours.palette.m3outlineVariant
                font: Tokens.font.title.large
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: Tr.tr("This page will be available in a future update.")
                color: Colours.palette.m3outlineVariant
                font: Tokens.font.body.large
            }
        }
    }
}
