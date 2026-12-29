import pathlib
p = pathlib.Path("project.yml"); s = p.read_text()
target = '''  CrestCopyCheck:
    type: bundle.ui-testing
    platform: iOS
    sources:
      - path: .copy-check/ui
    dependencies:
      - target: CrestMobile
    settings:
      base:
        GENERATE_INFOPLIST_FILE: YES
        PRODUCT_BUNDLE_IDENTIFIER: com.pauldavis.crest.mobile.copycheck
        TARGETED_DEVICE_FAMILY: "1,2"
        TEST_TARGET_NAME: CrestMobile
schemes:
  CrestCopyCheck:
    build:
      targets:
        CrestMobile: all
        CrestCopyCheck: [test]
    test:
      targets:
        - CrestCopyCheck
'''
assert s.count("\nschemes:\n") == 1
p.write_text(s.replace("\nschemes:\n", "\n" + target))
