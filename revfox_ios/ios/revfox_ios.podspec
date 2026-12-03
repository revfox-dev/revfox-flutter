Pod::Spec.new do |s|
  s.name             = 'revfox_ios'
  s.version          = '0.1.0'
  s.summary          = 'iOS implementation of the revfox Flutter plugin.'
  s.description      = <<-DESC
                       Bridges the RevFox iOS SDK to Flutter. RevFox wraps StoreKit 2,
                       reports transactions to a RevFox backend you run yourself, and
                       tells you what each customer is entitled to.
                       DESC
  s.homepage         = 'https://github.com/revfox-dev/revfox-flutter/tree/main/revfox_ios'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'The RevFox Authors' => 'tanyildiziresul@gmail.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'revfox_ios/Sources/revfox_ios/**/*'

  s.dependency 'Flutter'
  # RevFox is not on CocoaPods trunk: an app on CocoaPods adds it to its Podfile
  # from GitHub (see the revfox README). With Swift Package Manager, Flutter's
  # default, Package.swift fetches it instead.
  s.dependency 'RevFox', '~> 0.1.0'

  # RevFox is StoreKit 2 only.
  s.platform = :ios, '15.0'

  # Flutter.framework does not contain a i386 slice.
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'
end
