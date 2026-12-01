using System.Security.Cryptography;

using CrestCore.Contracts;

namespace CrestCore.Application;

/// Draws a shared password recipe with the system's cryptographic random source.
/// The caller owns the resulting bytes and can pass them directly to a native sink.
internal static class StrongPasswordGenerator {
    #region Static Variables

    private const int MaximumAttempts = 64;

    #endregion

    #region Actions - Generation

    internal static bool Draw(StrongPasswordRecipe recipe, Span<byte> destination) {
        int length = recipe.Segments * recipe.SegmentLength;
        if (length is < 1 or > StrongPasswordRecipe.MaximumLength || destination.Length < recipe.Length
            || recipe.Required.Count > length) return false;

        string pool = string.Concat(recipe.Groups);
        if (pool.Length == 0 || recipe.Required.Any(group => group.Length == 0)) return false;
        Span<int> positions = stackalloc int[length];
        for (int index = 0; index < length; index++) positions[index] = index;
        var pools = new string[length];

        Span<byte> body = stackalloc byte[length];
        try {
            for (int attempt = 0; attempt < MaximumAttempts; attempt++) {
                RandomNumberGenerator.Shuffle(positions);
                Array.Fill(pools, pool);
                for (int index = 0; index < recipe.Required.Count; index++) pools[positions[index]] = recipe.Required[index];
                if (!DrawBody(pools, recipe.MaxConsecutive, body)) continue;
                int offset = 0;
                for (int segment = 0; segment < recipe.Segments; segment++) {
                    if (segment > 0) {
                        foreach (char separator in recipe.Separator) destination[offset++] = (byte)separator;
                    }
                    body.Slice(segment * recipe.SegmentLength, recipe.SegmentLength).CopyTo(destination[offset..]);
                    offset += recipe.SegmentLength;
                }
                return true;
            }
            return false;
        } finally {
            CryptographicOperations.ZeroMemory(body);
        }
    }

    private static bool DrawBody(string[] pools, int maxConsecutive, Span<byte> body) {
        int run = 0;
        char previous = default;
        for (int index = 0; index < pools.Length; index++) {
            string pool = pools[index];
            bool limitsRun = maxConsecutive > 0 && run >= maxConsecutive;
            if (limitsRun && pool.All(character => character == previous)) return false;
            char next;
            do {
                next = pool[RandomNumberGenerator.GetInt32(pool.Length)];
            } while (limitsRun && next == previous);
            body[index] = (byte)next;
            run = next == previous ? run + 1 : 1;
            previous = next;
        }
        return true;
    }

    #endregion
}
