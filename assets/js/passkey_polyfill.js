(function (global) {
  "use strict";

  if (global.__passkeyGatewayInstalled) {
    return;
  }
  global.__passkeyGatewayInstalled = true;

  var FORCE_POLYFILL = Boolean(global.__passkeyGatewayForcePolyfill);

  // ---- Base64URL <-> ArrayBuffer helpers ----

  function toUint8Array(input) {
    if (input instanceof ArrayBuffer) {
      return new Uint8Array(input);
    }
    if (ArrayBuffer.isView(input)) {
      return new Uint8Array(input.buffer, input.byteOffset, input.byteLength);
    }
    throw new TypeError("Expected ArrayBuffer or ArrayBufferView");
  }

  function bufferToBase64Url(input) {
    if (input == null) return null;
    var bytes = toUint8Array(input);
    var binary = "";
    for (var i = 0; i < bytes.byteLength; i++) {
      binary += String.fromCharCode(bytes[i]);
    }
    return global
      .btoa(binary)
      .replace(/\+/g, "-")
      .replace(/\//g, "_")
      .replace(/=+$/g, "");
  }

  function base64UrlToBuffer(base64url) {
    if (base64url == null) return null;
    var base64 = String(base64url).replace(/-/g, "+").replace(/_/g, "/");
    while (base64.length % 4 !== 0) {
      base64 += "=";
    }
    var binary = global.atob(base64);
    var bytes = new Uint8Array(binary.length);
    for (var i = 0; i < binary.length; i++) {
      bytes[i] = binary.charCodeAt(i);
    }
    return bytes.buffer;
  }

  // ---- Native Flutter Bridge helper ----

  function waitForBridge(timeoutMs) {
    return new Promise(function (resolve, reject) {
      var start = Date.now();
      function check() {
        if (
          global.flutter_inappwebview &&
          typeof global.flutter_inappwebview.callHandler === "function"
        ) {
          resolve(global.flutter_inappwebview);
          return;
        }
        if (Date.now() - start >= timeoutMs) {
          reject(new Error("PasskeyGateway native bridge is unavailable"));
          return;
        }
        global.setTimeout(check, 25);
      }
      check();
    });
  }

  function callNative(handlerName, payload) {
    return waitForBridge(3000).then(function (bridge) {
      return bridge.callHandler(handlerName, payload);
    });
  }

  // ---- WebAuthn Option Serializers ----

  function serializeDescriptorList(list) {
    if (!Array.isArray(list)) return [];
    return list.map(function (item) {
      return {
        type: item.type || "public-key",
        id: bufferToBase64Url(item.id),
        transports: Array.isArray(item.transports) ? item.transports : undefined
      };
    });
  }

  function serializeCreationOptions(publicKey) {
    return {
      origin: global.location ? global.location.origin : "",
      rp: publicKey.rp || {},
      user: {
        id: bufferToBase64Url(publicKey.user && publicKey.user.id),
        name: publicKey.user && publicKey.user.name,
        displayName: publicKey.user && publicKey.user.displayName
      },
      challenge: bufferToBase64Url(publicKey.challenge),
      pubKeyCredParams: publicKey.pubKeyCredParams || [],
      timeout: publicKey.timeout,
      excludeCredentials: serializeDescriptorList(publicKey.excludeCredentials),
      authenticatorSelection: publicKey.authenticatorSelection,
      attestation: publicKey.attestation || "none",
      extensions: publicKey.extensions || {}
    };
  }

  function serializeRequestOptions(publicKey) {
    return {
      origin: global.location ? global.location.origin : "",
      challenge: bufferToBase64Url(publicKey.challenge),
      timeout: publicKey.timeout,
      rpId:
        publicKey.rpId ||
        (global.location ? global.location.hostname : undefined),
      allowCredentials: serializeDescriptorList(publicKey.allowCredentials),
      userVerification: publicKey.userVerification || "preferred",
      extensions: publicKey.extensions || {}
    };
  }

  // ---- PublicKeyCredential Response Builders ----

  function buildCredentialObject(raw, isCreate) {
    if (!raw || raw.error) {
      var err = new DOMException(
        (raw && raw.message) || "WebAuthn operation failed",
        (raw && raw.name) || "NotAllowedError"
      );
      throw err;
    }

    var rawIdBuf = base64UrlToBuffer(raw.rawId || raw.id);
    var clientDataBuf = base64UrlToBuffer(raw.response.clientDataJSON);
    var responseObj;

    if (isCreate) {
      var attestationBuf = base64UrlToBuffer(raw.response.attestationObject);
      var authDataBuf = raw.response.authenticatorData
        ? base64UrlToBuffer(raw.response.authenticatorData)
        : null;
      var pubKeyBuf = raw.response.publicKey
        ? base64UrlToBuffer(raw.response.publicKey)
        : null;
      var transports = Array.isArray(raw.response.transports)
        ? raw.response.transports.slice()
        : ["internal"];

      responseObj = {
        clientDataJSON: clientDataBuf,
        attestationObject: attestationBuf,
        getTransports: function () {
          return transports.slice();
        },
        getAuthenticatorData: function () {
          return authDataBuf;
        },
        getPublicKey: function () {
          return pubKeyBuf;
        },
        getPublicKeyAlgorithm: function () {
          return typeof raw.response.publicKeyAlgorithm === "number"
            ? raw.response.publicKeyAlgorithm
            : -7;
        }
      };
    } else {
      responseObj = {
        clientDataJSON: clientDataBuf,
        authenticatorData: base64UrlToBuffer(raw.response.authenticatorData),
        signature: base64UrlToBuffer(raw.response.signature),
        userHandle: raw.response.userHandle
          ? base64UrlToBuffer(raw.response.userHandle)
          : null
      };
    }

    var clientExtensionResults = raw.clientExtensionResults || {};

    return {
      id: raw.id,
      rawId: rawIdBuf,
      type: raw.type || "public-key",
      authenticatorAttachment: raw.authenticatorAttachment || "platform",
      response: responseObj,
      getClientExtensionResults: function () {
        return clientExtensionResults;
      },
      toJSON: function () {
        return raw;
      }
    };
  }

  // ---- Feature Detection ----

  var hasNativePKC = typeof global.PublicKeyCredential === "function";
  var hasNativeCreds =
    typeof global.navigator !== "undefined" &&
    !!global.navigator.credentials &&
    typeof global.navigator.credentials.create === "function" &&
    typeof global.navigator.credentials.get === "function";

  var shouldPolyfill = FORCE_POLYFILL || !hasNativePKC || !hasNativeCreds;

  global.__passkeyGatewayStatus = {
    nativeSupported: hasNativePKC && hasNativeCreds,
    polyfillActive: shouldPolyfill,
    forced: FORCE_POLYFILL
  };

  function installPolyfill() {
    function PolyfillPublicKeyCredential() {
      throw new TypeError("Illegal constructor");
    }

    PolyfillPublicKeyCredential.isUserVerifyingPlatformAuthenticatorAvailable =
      function () {
        return callNative("passkeyIsUVPAA", {
          origin: global.location ? global.location.origin : ""
        }).then(function (res) {
          return Boolean(res);
        });
      };

    PolyfillPublicKeyCredential.isConditionalMediationAvailable = function () {
      return Promise.resolve(false);
    };

    global.PublicKeyCredential = PolyfillPublicKeyCredential;

    var originalCreds = global.navigator.credentials || {};
    var originalCreate =
      typeof originalCreds.create === "function"
        ? originalCreds.create.bind(originalCreds)
        : null;
    var originalGet =
      typeof originalCreds.get === "function"
        ? originalCreds.get.bind(originalCreds)
        : null;

    var wrappedCreds = {
      create: function (options) {
        if (options && options.publicKey) {
          var payload = serializeCreationOptions(options.publicKey);
          return callNative("passkeyCreate", payload).then(function (res) {
            return buildCredentialObject(res, true);
          });
        }
        if (originalCreate) {
          return originalCreate(options);
        }
        return Promise.reject(
          new DOMException("Unsupported credential type", "NotSupportedError")
        );
      },
      get: function (options) {
        if (options && options.publicKey) {
          var payload = serializeRequestOptions(options.publicKey);
          return callNative("passkeyGet", payload).then(function (res) {
            return buildCredentialObject(res, false);
          });
        }
        if (originalGet) {
          return originalGet(options);
        }
        return Promise.reject(
          new DOMException("Unsupported credential type", "NotSupportedError")
        );
      }
    };

    try {
      Object.defineProperty(global.navigator, "credentials", {
        configurable: true,
        enumerable: true,
        get: function () {
          return wrappedCreds;
        }
      });
    } catch (e) {
      global.navigator.credentials = wrappedCreds;
    }

    global.__passkeyGatewayStatus.polyfillActive = true;
  }

  if (shouldPolyfill) {
    installPolyfill();
  }

  // Report detected status to Flutter host once bridge is ready.
  callNative("passkeySupportReport", {
    nativeSupported: hasNativePKC && hasNativeCreds,
    polyfillActive: global.__passkeyGatewayStatus.polyfillActive,
    forced: FORCE_POLYFILL,
    origin: global.location ? global.location.origin : "",
    userAgent: global.navigator ? global.navigator.userAgent : ""
  }).catch(function () {
    // Ignore if page closes before bridge attaches
  });
})(window);
