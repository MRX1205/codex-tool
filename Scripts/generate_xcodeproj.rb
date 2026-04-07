#!/usr/bin/env ruby

require 'fileutils'
require 'pathname'
require 'xcodeproj'

ROOT = File.expand_path('..', __dir__)
PROJECT_PATH = File.join(ROOT, 'CodexAccountSwitcher.xcodeproj')
APP_ROOT = File.join(ROOT, 'CodexAccountSwitcher')
TEST_ROOT = File.join(ROOT, 'CodexAccountSwitcherTests')

FileUtils.rm_rf(PROJECT_PATH)

project = Xcodeproj::Project.new(PROJECT_PATH)
project.root_object.attributes['LastSwiftUpdateCheck'] = '1600'
project.root_object.attributes['LastUpgradeCheck'] = '1600'

app_target = project.new_target(:application, 'CodexAccountSwitcher', :osx, '14.0')
test_target = project.new_target(:unit_test_bundle, 'CodexAccountSwitcherTests', :osx, '14.0')
test_target.add_dependency(app_target)

app_bundle_id = 'local.codex.accountswitcher'
test_bundle_id = 'local.codex.accountswitcher.tests'

[app_target, test_target].each do |target|
  target.build_configurations.each do |config|
    config.build_settings['SWIFT_VERSION'] = '5.10'
    config.build_settings['MACOSX_DEPLOYMENT_TARGET'] = '14.0'
    config.build_settings['GENERATE_INFOPLIST_FILE'] = 'YES'
    config.build_settings['CLANG_ENABLE_MODULES'] = 'YES'
    config.build_settings['CODE_SIGN_STYLE'] = 'Automatic'
    config.build_settings['ENABLE_HARDENED_RUNTIME'] = 'YES'
  end
end

app_target.build_configurations.each do |config|
  config.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] = app_bundle_id
  config.build_settings['ASSETCATALOG_COMPILER_APPICON_NAME'] = 'AppIcon'
  config.build_settings['INFOPLIST_KEY_CFBundleDisplayName'] = 'Codex 账号切换器'
  config.build_settings['PRODUCT_NAME'] = '$(TARGET_NAME)'
  config.build_settings['SWIFT_EMIT_LOC_STRINGS'] = 'NO'
end

test_target.build_configurations.each do |config|
  config.build_settings['PRODUCT_BUNDLE_IDENTIFIER'] = test_bundle_id
  config.build_settings['TEST_HOST'] = '$(BUILT_PRODUCTS_DIR)/CodexAccountSwitcher.app/Contents/MacOS/CodexAccountSwitcher'
  config.build_settings['BUNDLE_LOADER'] = '$(TEST_HOST)'
  config.build_settings['PRODUCT_NAME'] = '$(TARGET_NAME)'
end

project_group = project.main_group
app_group = project_group.new_group('CodexAccountSwitcher', 'CodexAccountSwitcher')
test_group = project_group.new_group('CodexAccountSwitcherTests', 'CodexAccountSwitcherTests')
scripts_group = project_group.new_group('Scripts', 'Scripts')
scripts_group.new_file('Scripts/generate_xcodeproj.rb')

Pathname.glob(File.join(APP_ROOT, '**/*.swift')).sort.each do |path|
  relative_path = path.relative_path_from(Pathname.new(APP_ROOT)).to_s
  file_ref = app_group.new_file(relative_path)
  app_target.source_build_phase.add_file_reference(file_ref, true)
end

Pathname.glob(File.join(APP_ROOT, 'Resources/**/*.xcassets')).sort.each do |path|
  relative_path = path.relative_path_from(Pathname.new(APP_ROOT)).to_s
  file_ref = app_group.new_file(relative_path)
  app_target.resources_build_phase.add_file_reference(file_ref, true)
end

Pathname.glob(File.join(TEST_ROOT, '**/*.swift')).sort.each do |path|
  relative_path = path.relative_path_from(Pathname.new(TEST_ROOT)).to_s
  file_ref = test_group.new_file(relative_path)
  test_target.source_build_phase.add_file_reference(file_ref, true)
end

project.save

scheme = Xcodeproj::XCScheme.new
scheme.add_build_target(app_target)
scheme.add_test_target(test_target)
scheme.set_launch_target(app_target)
scheme.save_as(PROJECT_PATH, 'CodexAccountSwitcher', true)
