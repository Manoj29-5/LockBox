import unittest
import json
from app import app
from unittest.mock import patch

class TestFlaskRoutes(unittest.TestCase):

    def setUp(self):
        app.config['TESTING'] = True
        app.config['SECRET_KEY'] = 'test-secret'
        self.client = app.test_client()

    def test_redirect_login(self):
        response = self.client.get('/')
        self.assertEqual(response.status_code, 302)
        self.assertIn('/login', response.location)

    def test_login_page_load(self):
        response = self.client.get('/login')
        self.assertEqual(response.status_code, 200)

    def test_registration_page_load(self):
        response = self.client.get('/register')
        self.assertEqual(response.status_code, 200)

    def test_dashboard_redirects_when_not_logged_in(self):
        response = self.client.get('/dashboard')
        self.assertEqual(response.status_code, 302)
        self.assertIn('/login', response.location)

    def test_anomalies_redirects_when_not_logged_in(self):
        response = self.client.get('/anomalies')
        self.assertEqual(response.status_code, 302)
        self.assertIn('/login', response.location)

    def test_dashboard_loads_when_logged_in(self):
        with self.client.session_transaction() as session:
            session['user'] = {
                'name': 'Austin',
                'email': 'austin@test.com',
                'user_id': 'USER12345',
                'pin': '1976',
                'password': 'fafadfa'
            }

        with patch('app.get_anomalies', return_value=[]), \
             patch('app.get_accesslogs', return_value=[]):
            response = self.client.get('/dashboard')
            self.assertEqual(response.status_code, 200)

    @patch('app.get_user_by_email')
    def test_login_wrong_password_stays_on_login(self, mock_get_user):
        mock_get_user.return_value = {
            'name': 'Austin',
            'email': 'austin@test.com',
            'id': 'USER12345',
            'pin': '1976',
            'password': 'fafadfa'
        }

        response = self.client.post('/login', data={
            'name': 'Austin',
            'email': 'austin@test.com',
            'password': 'wrong'
        })

        self.assertEqual(response.status_code, 302)
        self.assertIn('/login', response.location)

    def test_logout_clears_session(self):
        with self.client.session_transaction() as session:
            session['user'] = {'name': 'Austin', 'email': 'austin@test.com'}

        self.client.get('/logout')

        with self.client.session_transaction() as session:
            self.assertNotIn('user', session)

    def test_register_missing_fields_redirects_back(self):
        response = self.client.post('/register', data={
            'name': 'Austin',
            'email': 'austin@test.com'
        })

        self.assertEqual(response.status_code, 302)
        self.assertIn('/register', response.location)

    def test_returns_11_slots(self):
        response = self.client.get('/api/slots')
        self.assertEqual(response.status_code, 200)

        data = json.loads(response.data)
        self.assertIn('slots', data)
        self.assertEqual(len(data['slots']), 11)
        self.assertEqual(data['slots'][0]['hour'], 8)
        self.assertEqual(data['slots'][-1]['hour'], 18)


if __name__ == '__main__':
    unittest.main(verbosity=2)
