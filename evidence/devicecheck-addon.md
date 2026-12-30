# `devicecheck.node` — addon evidence

Path: `/Applications/ChatGPT.app/Contents/Resources/native/devicecheck.node`
Size: 106,272 bytes
SHA-256: `be8b763bd00fc286e32fa7b6ffe43cc13414bcfdb68285c5b35dd35d2a869bab`
CDHash: `bfe850acaae179ac2dbed1779f659864a4d4c2b7`
Signature: Developer ID Application: OpenAI OpCo, LLC (2DC432GLL2), hardened runtime, timestamp 2026-09-29 16:21:06.

## Linked frameworks

```text
/System/Library/Frameworks/DeviceCheck.framework/Versions/A/DeviceCheck
/System/Library/Frameworks/Foundation.framework/Versions/C/Foundation
/usr/lib/libc++.1.dylib
/usr/lib/libSystem.B.dylib
/usr/lib/libobjc.A.dylib
```

## Exports

```text
napi_register_module_v1
node_api_module_get_api_version_v1
```

JS-visible exports: `generateToken`, `isSupported`.

## Relevant strings

```text
generateToken
isSupported
supported
tokenBase64
latencyMs
error
timed out waiting for DeviceCheck token
DeviceCheck returned no token
currentDevice
generateTokenWithCompletionHandler:
base64EncodedStringWithOptions:
```

## Direct invocation from plain Node.js

```text
$ node -e 'const m=require("/Applications/ChatGPT.app/Contents/Resources/native/devicecheck.node"); console.log(Object.keys(m), m.isSupported())'
[ 'generateToken', 'isSupported' ] true

$ node -e '… m.generateToken().then(r=>console.log(r.supported, r.latencyMs, r.tokenBase64.length, Buffer.from(r.tokenBase64,"base64").length, Buffer.from(r.tokenBase64,"base64").subarray(0,16).toString("hex")))'
true 20.583875 3004 2251 02000000a4b9d0d882c6fa1a76caad7b
```

The token value itself was not stored. Prefix `02000000` and length ~2251 bytes were consistent across two invocations.

## Code-signing entitlements

`codesign -d --entitlements :- devicecheck.node` shows no separate entitlements (dylib inherits app context). App entitlements include network client, JIT, unsigned executable memory, keychain groups, app groups; no explicit DeviceCheck entitlement in the app or provisioning profile.
