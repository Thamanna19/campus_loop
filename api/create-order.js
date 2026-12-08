// POST /api/create-order  { requestId }
// Creates a Razorpay order for a lender's payment request. The amount is read
// from the request itself, so the borrower can never change what they pay.
const { verifyFirebaseUser, getPaymentRequest, handleCors } = require('./_auth');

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

    const { requestId } = req.body || {};
    const request = await getPaymentRequest(requestId, user.idToken);
    if (!request) {
      return res.status(404).json({ error: 'Payment request not found' });
    }
    if (request.borrowerId !== user.uid) {
      return res.status(403).json({ error: 'This request is not addressed to you' });
    }
    if (request.status !== 'pending') {
      return res.status(409).json({ error: `Request is already ${request.status}` });
    }
    if (!Number.isInteger(request.amount) || request.amount < 1 || request.amount > 50000) {
      return res.status(400).json({ error: 'Invalid amount on request' });
    }

    const rzp = await fetch('https://api.razorpay.com/v1/orders', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization:
          'Basic ' + Buffer.from(`${keyId}:${keySecret}`).toString('base64'),
      },
      body: JSON.stringify({
        amount: request.amount * 100, // paise
        currency: 'INR',
        receipt: `cl_${requestId}`.slice(0, 40),
        notes: { uid: user.uid, requestId },
      }),
    });

    const order = await rzp.json();
    if (!rzp.ok) {
      return res
        .status(502)
        .json({ error: (order.error && order.error.description) || 'Razorpay error' });
    }

    return res.status(200).json({
      orderId: order.id,
      amount: order.amount,
      currency: order.currency,
      description: request.listingTitle,
      keyId, // public key id, safe to send to the client
    });
  } catch (e) {
    return res.status(500).json({ error: e.message });
  }
};
