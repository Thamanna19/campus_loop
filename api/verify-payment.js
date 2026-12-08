// POST /api/verify-payment  { requestId, orderId, paymentId, signature }
// Checks Razorpay's HMAC signature, then asks Razorpay itself whether the
// order is paid and belongs to this request.
const crypto = require('crypto');
const { verifyFirebaseUser, handleCors } = require('./_auth');

module.exports = async (req, res) => {
  if (handleCors(req, res)) return;
  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Method not allowed' });
  }

  const keyId = process.env.RAZORPAY_KEY_ID;
  const keySecret = process.env.RAZORPAY_KEY_SECRET;
  if (!keyId || !keySecret) {
    return res.status(500).json({ error: 'Razorpay is not configured' });
  }

  try {
    const user = await verifyFirebaseUser(req);
    if (!user) return res.status(401).json({ error: 'Please log in first' });

    const { requestId, orderId, paymentId, signature } = req.body || {};
    if (!requestId || !orderId || !paymentId || !signature) {
      return res.status(400).json({ error: 'Missing payment details' });
    }

    const expected = crypto
      .createHmac('sha256', keySecret)
      .update(`${orderId}|${paymentId}`)
      .digest('hex');
    const a = Buffer.from(expected);
    const b = Buffer.from(String(signature));
    if (!(a.length === b.length && crypto.timingSafeEqual(a, b))) {
      return res.status(400).json({ verified: false });
    }

    const orderRes = await fetch(
      `https://api.razorpay.com/v1/orders/${encodeURIComponent(orderId)}`,
      {
        headers: {
          Authorization:
            'Basic ' + Buffer.from(`${keyId}:${keySecret}`).toString('base64'),
        },
      },
    );
    const order = await orderRes.json();
    const ok =
      orderRes.ok &&
      order.status === 'paid' &&
      order.notes &&
      order.notes.requestId === requestId &&
      order.notes.uid === user.uid;

    return res.status(ok ? 200 : 400).json({ verified: !!ok });
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
};
