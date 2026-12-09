// tools/mqstub.js - a stand-in for a ZOSCII MQ server, for the tests: the two calls BASIC5's DATA
// READ / DATA WRITE make, answered as the C# client (CyborgUnicorn.UNINTELLIGENCE's MQClient.cs)
// expects them answered. Not ZOSCII MQ itself.
// © 2026 Cyborg Unicorn Pty Ltd
//
//   node tools/mqstub.js DIR [port] [address]      (default 8080 on 127.0.0.1; queues are folders in DIR)
//
//   POST, multipart/form-data: action=publish, q, r, msg (a file part)  -> {"error":"","result":name,...}
//   POST, form-urlencoded: action=fetch&q=...&after=pointer             -> the next message's bytes, its
//        name in Content-Disposition: attachment; filename="..."; nothing after the pointer: no such header
'use strict';
var http = require('http'), fs = require('fs'), path = require('path');
var DIR = process.argv[2], PORT = parseInt(process.argv[3] || '8080', 10), ADDR = process.argv[4] || '127.0.0.1';
if (!DIR) { console.log('node tools/mqstub.js DIR [port] [address]'); process.exit(1); }
var intSeq = 0;
function qdir(q) { if (!/^[A-Za-z0-9_-]{1,64}$/.test(q || '')) { return null; } return path.join(DIR, q); }
function json(res, code, o) { var b = Buffer.from(JSON.stringify(o)); res.writeHead(code, { 'Content-Type': 'application/json', 'Content-Length': b.length }); res.end(b); }
function parts(body, strBoundary)
{
	// a multipart body's fields: name -> Buffer
	var out = {}, sep = Buffer.from('--' + strBoundary), at = body.indexOf(sep), next, head, name, m, k;
	while (at >= 0)
	{
		at += sep.length;
		if (body.slice(at, at + 2).toString() === '--') { break; }
		next = body.indexOf(sep, at);
		if (next < 0) { break; }
		k = body.indexOf('\r\n\r\n', at);
		head = body.slice(at, k).toString('latin1');
		m = /name="([^"]*)"/.exec(head); name = m ? m[1] : '';
		out[name] = body.slice(k + 4, next - 2);		// (less the CR LF before the boundary)
		at = next;
	}
	return out;
}
http.createServer(function(req, res)
{
	var arr = [];
	req.on('data', function(d) { arr.push(d); });
	req.on('end', function()
	{
		var body = Buffer.concat(arr), ct = req.headers['content-type'] || '', f = {}, m, d, names, n, strName;
		if (parseInt(req.headers['content-length'] || '-1', 10) !== body.length) { json(res, 400, { error: 'length' }); return; }
		m = /boundary=(.+)$/.exec(ct);
		if (m) { f = parts(body, m[1]); Object.keys(f).forEach(function(k) { if (k !== 'msg') { f[k] = f[k].toString(); } }); }
		else { body.toString('latin1').split('&').forEach(function(p) { var i = p.indexOf('='); if (i > 0) { try { f[p.slice(0, i)] = decodeURIComponent(p.slice(i + 1)); } catch (e) { f[p.slice(0, i)] = ''; } } }); }
		d = qdir(f.q);
		if (f.action === 'publish')
		{
			if (!d || !f.msg || !/^\d{4}$/.test(f.r || '')) { json(res, 200, { error: 'bad publish', result: '', message: '' }); return; }
			fs.mkdirSync(d, { recursive: true });
			intSeq++;
			strName = '20261207123456000-' + ('00000' + intSeq).slice(-5) + '.bin';   // (a set time, the test Pi's clock: the same names every run)
			fs.writeFileSync(path.join(d, strName), f.msg);
			json(res, 200, { error: '', result: strName, message: 'published' });
		}
		else if (f.action === 'fetch')
		{
			names = d && fs.existsSync(d) ? fs.readdirSync(d).sort() : [];
			n = names.filter(function(x) { return x > (f.after || ''); })[0];
			if (!n) { json(res, 200, { error: '', result: '', message: 'nothing new' }); return; }
			d = fs.readFileSync(path.join(d, n));
			res.writeHead(200, { 'Content-Type': 'application/octet-stream', 'Content-Disposition': 'attachment; filename="' + n + '"', 'Content-Length': d.length });
			res.end(d);
		}
		else { json(res, 200, { error: 'unknown action', result: '', message: '' }); }
	});
}).listen(PORT, ADDR, function() { console.log('mqstub on ' + ADDR + ':' + PORT + ', queues in ' + DIR); });
