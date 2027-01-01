/** Contract bytes crossing either WebKit page messages or the Chromium shell. */
export class WireBase64 {
    // #region Actions - Encoding

    public static encode(bytes: Uint8Array): string {
        if ("toBase64" in bytes && typeof bytes.toBase64 === "function") return bytes.toBase64();
        const chunk = 0x8000;
        let text = "";
        for (let start = 0; start < bytes.length; start += chunk) {
            text += String.fromCharCode(...bytes.subarray(start, start + chunk));
        }
        return btoa(text);
    }

    public static decode(text: string): Uint8Array {
        if ("fromBase64" in Uint8Array && typeof Uint8Array.fromBase64 === "function")
            return Uint8Array.fromBase64(text);
        const binary = atob(text);
        const bytes = new Uint8Array(binary.length);
        for (let index = 0; index < binary.length; index++) bytes[index] = binary.charCodeAt(index);
        return bytes;
    }

    // #endregion
}
