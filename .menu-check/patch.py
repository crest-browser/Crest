import pathlib
p = pathlib.Path("project.yml"); s = p.read_text()
target = '''  CrestMenuCheck:
    type: bundle.ui-testing
    platform: iOS
    sources:
      - path: .menu-check/ui
    dependencies:
      - target: CrestMobile
    settings:
      base:
        GENERATE_INFOPLIST_FILE: YES
        PRODUCT_BUNDLE_IDENTIFIER: com.pauldavis.crest.mobile.menucheck
        TARGETED_DEVICE_FAMILY: "1,2"
        TEST_TARGET_NAME: CrestMobile
schemes:
  CrestMenuCheck:
    build:
      targets:
        CrestMobile: all
        CrestMenuCheck: [test]
    test:
      targets:
        - CrestMenuCheck
'''
assert s.count("\nschemes:\n") == 1
p.write_text(s.replace("\nschemes:\n", "\n" + target))
# The open tabs' look comes from the launch environment, so each look can be filmed.
d = pathlib.Path("CrestCore/src/CrestCore/Contracts/Appearance/DeviceAppearance.cs"); s = d.read_text()
a = "        OpenTabsLook.Rows, AppearanceSwitch"
assert s.count(a) == 1
d.write_text(s.replace(a, '        OpenTabsLook.Named(System.Environment.GetEnvironmentVariable("CREST_TEST_LOOK") ?? "grid") ?? OpenTabsLook.Grid, AppearanceSwitch'))
# Tries a backdrop and a shadow for the zoom, chosen by the launch environment.
z = pathlib.Path("CrestMobile/Features/Sidebar/MobileBrowserSidebar/Components/Tabs/Support/View+MobileTabTransitionSource.swift"); s = z.read_text()
a = "style: .continuous))\n"
if a in s:
    z.write_text(s.replace(a, '''style: .continuous))
                        .background(["ground": Color(red: 0.97, green: 0.95, blue: 0.9), "blue": Color.blue][ProcessInfo.processInfo.environment["CREST_TEST_BACK"] ?? ""] ?? .clear)
'''))
