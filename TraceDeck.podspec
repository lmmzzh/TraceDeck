Pod::Spec.new do |s|
  s.name             = 'TraceDeck'
  s.version          = '0.1.0'
  s.summary          = 'On-device iOS debug panel for HTTP, analytics and optional WebSocket logs.'
  s.homepage         = 'https://github.com/lmmzzh/TraceDeck'
  s.license          = { :type => 'MIT', :file => 'LICENSE' }
  s.author           = { 'lmmzzh' => 'lmmzzh@users.noreply.github.com' }
  s.source           = { :git => 'https://github.com/lmmzzh/TraceDeck.git', :tag => s.version.to_s }
  s.ios.deployment_target = '15.0'
  s.source_files     = 'Sources/TraceDeck/**/*.swift'
  s.swift_version    = '5.9'
  s.frameworks       = 'UIKit', 'SwiftUI'
end
