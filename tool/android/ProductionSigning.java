import java.io.OutputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.KeyStore;
import java.security.MessageDigest;
import java.security.PrivateKey;
import java.security.cert.Certificate;
import java.util.HexFormat;
import java.util.Locale;
import java.util.jar.JarFile;

class ProductionSigning {
    public static void main(String[] args) throws Exception {
        String expectedFingerprint = args[0];
        if (args.length == 1) {
            KeyStore store = KeyStore.getInstance("PKCS12");
            try (var input = Files.newInputStream(Path.of(System.getenv("CM_KEYSTORE_PATH")))) {
                store.load(input, System.getenv("CM_KEYSTORE_PASSWORD").toCharArray());
            }
            String alias = System.getenv("CM_KEY_ALIAS");
            if (!(store.getKey(alias, System.getenv("CM_KEY_PASSWORD").toCharArray()) instanceof PrivateKey)) {
                throw new IllegalStateException("Production alias must contain an accessible private key");
            }
            verifyCertificate(store.getCertificate(alias), expectedFingerprint, "production keystore");
            System.out.println("PKCS12 private key is accessible and the production certificate matches.");
            return;
        }

        try (JarFile bundle = new JarFile(args[1], true)) {
            String actualFingerprint = null;
            var entries = bundle.entries();
            while (entries.hasMoreElements()) {
                var entry = entries.nextElement();
                String name = entry.getName().toUpperCase(Locale.ROOT);
                if (entry.isDirectory() || name.matches("META-INF/(MANIFEST\\.MF|[^/]+\\.(SF|RSA|DSA|EC)|SIG-[^/]+)")) {
                    continue;
                }
                // Reading the full entry triggers JAR signature and digest verification.
                try (var input = bundle.getInputStream(entry)) {
                    input.transferTo(OutputStream.nullOutputStream());
                }
                var signers = entry.getCodeSigners();
                if (signers == null || signers.length != 1) {
                    throw new SecurityException("Expected exactly one signer for " + entry.getName());
                }
                actualFingerprint = verifyCertificate(
                    signers[0].getSignerCertPath().getCertificates().get(0), expectedFingerprint, entry.getName());
            }
            if (actualFingerprint == null) {
                throw new SecurityException("AAB contains no verified entries");
            }
            System.out.println("Actual certificate SHA-256: " + actualFingerprint);
            System.out.println("AAB signature verified: " + args[1]);
        }
    }

    private static String verifyCertificate(Certificate certificate, String expected, String location) throws Exception {
        String actual = HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(certificate.getEncoded()));
        if (!expected.equals(actual)) {
            throw new SecurityException("Signing certificate SHA-256 mismatch for " + location + ". Expected: " + expected + ". Actual: " + actual);
        }
        return actual;
    }
}
