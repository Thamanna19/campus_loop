// Verifies a Firebase ID token by asking Google's Identity Toolkit.
// Needs FIREBASE_API_KEY (the Web API key from your Firebase project).
// Returns { uid, email, idToken } or null.
async function verifyFirebaseUser(req) {
  const header = req.headers.authorization || '';
  const idToken = header.startsWith('Bearer ') ? header.slice(7) : '';
  if (!idToken) return null;

  const apiKey = process.env.FIREBASE_API_KEY;
  if (!apiKey) throw new Error('FIREBASE_API_KEY is not configured');

  const res = await fetch(
    `https://identitytoolkit.googleapis.com/v1/accounts:lookup?key=${apiKey}`,
    {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ idToken }),
    },
  );
  if (!res.ok) return null;
  const data = await res.json();
  const user = data.users && data.users[0];
  return user ? { uid: user.localId, email: user.email || '', idToken } : null;
}

// Reads a paymentRequests/{id} document as the signed-in user (Firestore
// security rules decide whether they may see it). Returns a plain object.
async function getPaymentRequest(requestId, idToken) {
  const projectId = process.env.FIREBASE_PROJECT_ID;
  if (!projectId) throw new Error('FIREBASE_PROJECT_ID is not configured');
  if (!/^[A-Za-z0-9]{10,40}$/.test(String(requestId || ''))) return null;

  const res = await fetch(
    `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents/paymentRequests/${requestId}`,
    { headers: { Authorization: `Bearer ${idToken}` } },
  );
  if (!res.ok) return null;
  const f = (await res.json()).fields || {};
  return {
    borrowerId: f.borrowerId && f.borrowerId.stringValue,
    lenderId: f.lenderId && f.lenderId.stringValue,
    status: f.status && f.status.stringValue,
    amount: f.amount ? Number(f.amount.integerValue) : NaN,
    listingTitle: (f.listingTitle && f.listingTitle.stringValue) || '',
  };
}

// Lets the app call these functions from another origin (e.g. a local
// `flutter run` pointed at the deployed API). Auth is a bearer token, not
// cookies, so a wildcard origin is safe. Returns true if the request was a
// preflight and has already been answered.
function handleCors(req, res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
  if (req.method === 'OPTIONS') {
    res.status(204).end();
    return true;
  }
  return false;
}

module.exports = { verifyFirebaseUser, getPaymentRequest, handleCors };
