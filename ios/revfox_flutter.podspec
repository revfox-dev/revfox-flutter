Pod::Spec.new do |s|
  s.name             = 'revfox_flutter'
  s.version          = '0.1.0'
  s.summary          = 'Flutter plugin for RevFox in-app purchases and subscriptions.'
  s.description      = <<-DESC
                       Bridges the RevFox iOS SDK to Flutter. RevFox wraps StoreKit 2,
                       reports transactions to a RevFox backend you run yourself, and
                       tells you what each customer is entitled to.
                       DESC
  s.homepage         = 'https://github.com/RevenueFox/revfox-flutter'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'RevenueFox' => 'tanyildiziresul@gmail.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'

  s.dependency 'Flutter'
  s.dependency 'RevFox', '~> 0.1.0'

  # RevFox is StoreKit 2 only.
  s.platform = :ios, '16.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end
