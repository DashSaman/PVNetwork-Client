# Run once on a freshly generated Flutter iOS or macOS host. Requires xcodeproj.
require 'xcodeproj'
require 'fileutils'
root = File.expand_path(ARGV.fetch(0))
version = File.read(File.join(root, '..', 'pubspec.yaml')).match(/^version:[ \t]*(\d+\.\d+\.\d+)\+(\d+)[ \t]*\r?$/)
abort 'Expected a semantic version and numeric build in the Flutter host' unless version
src = File.expand_path('../universal/patches/ios', __dir__)
project = Xcodeproj::Project.open(File.join(root, 'Runner.xcodeproj'))
app = project.targets.find { |t| t.name == 'Runner' }
abort 'Expected a fresh Runner target' unless app && !project.targets.any? { |t| t.name == 'PVOpenVPN' }
mac = File.basename(root) == 'macos'
host_plist = File.join(root, 'Runner', 'Info.plist')
host_metadata = Xcodeproj::Plist.read_from_path(host_plist)
host_metadata['CFBundleLocalizations'] = %w[en fa ar zh-Hans de tr ja ru]
host_metadata['NSCameraUsageDescription'] = 'Scan a QR code to import your VPN configuration. Images are processed on this device.'
Xcodeproj::Plist.write_to_path(host_metadata, host_plist)
if mac
  appinfo = File.join(root,'Runner','Configs','AppInfo.xcconfig')
  info = File.read(appinfo)
  bundle = info[/^PRODUCT_BUNDLE_IDENTIFIER\s*=\s*(\S+)/, 1].to_s
  File.write(appinfo,info.sub(/^PRODUCT_NAME = .+$/, 'PRODUCT_NAME = PVNetwork'))
else
  bundle = app.build_configurations.first.build_settings.fetch('PRODUCT_BUNDLE_IDENTIFIER')
end
abort 'Missing real bundle prefix' if bundle.empty? || bundle.include?('$')
ext = project.new_target(:app_extension, 'PVOpenVPN', mac ? :osx : :ios, mac ? '11.0' : '15.0')
ext.add_build_configuration('Profile', :release) unless ext.build_configurations.any? { |c| c.name == 'Profile' }
folder = File.join(root,'PVOpenVPN')
FileUtils.mkdir_p(folder)
group = project.main_group.new_group('PVOpenVPN','PVOpenVPN')
%w[PacketTunnelProvider.swift PVPacketFlow.swift].each do |name|
  FileUtils.cp(File.join(src,name),folder)
  ext.add_file_references([group.new_file(name)])
end
%w[libPVPacket.a PVPacket.h].each do |name|
  abort "Missing packet engine #{name}, run build_packet.py first" unless File.size?(File.join(folder,name))
end
%w[PVOpenVPN.swift PVIkev2.swift].each do |name|
  FileUtils.cp(File.join(src,name), File.join(root,'Runner'))
  app.add_file_references([project.main_group['Runner'].new_file(name)])
end
delegate = File.join(root,'Runner',mac ? 'MainFlutterWindow.swift' : 'AppDelegate.swift')
swift = File.read(delegate)
if mac
  declaration = 'class MainFlutterWindow: NSWindow {'
  anchor = 'RegisterGeneratedPlugins(registry: flutterViewController)'
  registration = 'pvOpenVPN.register(flutterViewController.registrar(forPlugin: "PVOpenVPN"))'
else
  declaration = 'FlutterImplicitEngineDelegate {'
  anchor = 'GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)'
  registration = 'if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "PVOpenVPN") { pvOpenVPN.register(registrar) }'
end
abort 'Flutter application template has changed' unless swift.include?(anchor) && swift.include?(declaration)
swift.sub!(declaration, declaration + "\n  private let pvOpenVPN = PVOpenVPN()")
swift.sub!(anchor, anchor + "\n    " + registration)
File.write(delegate,swift)
plist = Xcodeproj::Plist
plist.write_to_path({
  'CFBundleDisplayName'=>'PVNetwork VPN', 'CFBundleIdentifier'=>'$(PRODUCT_BUNDLE_IDENTIFIER)',
  'CFBundleName'=>'$(PRODUCT_NAME)', 'CFBundlePackageType'=>'XPC!',
  'CFBundleExecutable'=>'$(EXECUTABLE_NAME)', 'CFBundleVersion'=>'$(CURRENT_PROJECT_VERSION)',
  'CFBundleShortVersionString'=>'$(MARKETING_VERSION)', 'CFBundleInfoDictionaryVersion'=>'6.0',
  'NSExtension'=>{'NSExtensionPointIdentifier'=>'com.apple.networkextension.packet-tunnel',
                   'NSExtensionPrincipalClass'=>'$(PRODUCT_MODULE_NAME).PacketTunnelProvider'}
}, File.join(folder,'Info.plist'))
[app,ext].each do |target|
  target.build_configurations.each do |cfg|
    file = "#{target.name}/#{target.name}.entitlements"
    if mac && target == app
      file = cfg.name == 'Release' ? 'Runner/Release.entitlements' : 'Runner/DebugProfile.entitlements'
    end
    path = File.join(root,file)
    permissions = File.exist?(path) ? plist.read_from_path(path) : {}
    permissions['com.apple.developer.networking.networkextension'] = ['packet-tunnel-provider']
    permissions['com.apple.developer.networking.vpn.api'] = ['allow-vpn'] if target == app
    if mac
      permissions['com.apple.security.app-sandbox'] = true
      permissions['com.apple.security.network.client'] = true
      permissions['com.apple.security.files.user-selected.read-only'] = true if target == app
    end
    permissions['keychain-access-groups'] = ['$(AppIdentifierPrefix)$(PRODUCT_BUNDLE_IDENTIFIER)'] if target == app
    permissions['com.apple.security.device.camera'] = true if mac && target == app
    plist.write_to_path(permissions,path)
    cfg.build_settings['CODE_SIGN_ENTITLEMENTS'] = file
  end
end
ext.build_configurations.each do |cfg|
  cfg.build_settings.merge!('PRODUCT_BUNDLE_IDENTIFIER'=>"#{bundle}.OpenVPN",
    'PRODUCT_NAME'=>'PVOpenVPN', 'PRODUCT_MODULE_NAME'=>'PVOpenVPN',
    'INFOPLIST_FILE'=>'PVOpenVPN/Info.plist', 'SWIFT_VERSION'=>'5.0', 'SKIP_INSTALL'=>'YES',
    'APPLICATION_EXTENSION_API_ONLY'=>'YES', 'CURRENT_PROJECT_VERSION'=>version[2],'MARKETING_VERSION'=>version[1],
    'GENERATE_INFOPLIST_FILE'=>'NO')
  cfg.build_settings['TARGETED_DEVICE_FAMILY'] = '1,2' unless mac
  # OpenVPNAdapter is a static Swift package. Its Objective-C objects refer to
  # reachability and device APIs that must be resolved by the final extension.
  frameworks = %w[SystemConfiguration NetworkExtension Security CoreFoundation Foundation]
  cfg.build_settings['SWIFT_OBJC_BRIDGING_HEADER'] = 'PVOpenVPN/PVPacket.h'
  cfg.build_settings['LIBRARY_SEARCH_PATHS'] = ['$(inherited)', '$(PROJECT_DIR)/PVOpenVPN']
  frameworks << 'UIKit' unless mac
  cfg.build_settings['OTHER_LDFLAGS'] = ['$(inherited)', '-lPVPacket', '-lresolv'] +
    frameworks.flat_map { |name| ['-framework', name] }
end
objects = Xcodeproj::Project::Object
pkg = project.new(objects::XCRemoteSwiftPackageReference)
pkg.repositoryURL = 'https://github.com/ss-abramchuk/OpenVPNAdapter.git'
pkg.requirement = {'kind'=>'exactVersion','version'=>'0.8.0'}
project.root_object.package_references << pkg
dep = project.new(objects::XCSwiftPackageProductDependency)
dep.package = pkg
dep.product_name = 'OpenVPNAdapter'
ext.package_product_dependencies << dep
link = project.new(objects::PBXBuildFile)
link.product_ref = dep
ext.frameworks_build_phase.files << link
app.add_dependency(ext)
embed = app.new_copy_files_build_phase('Embed VPN Extension')
embed.dst_subfolder_spec = '13'
embed.add_file_reference(ext.product_reference).settings = {'ATTRIBUTES'=>['RemoveHeadersOnCopy']}
app.build_phases.delete(embed)
app.build_phases.insert(0,embed)
project.save
