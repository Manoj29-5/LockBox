import unittest
from unittest.mock import patch, MagicMock
from firebase_client import register_new_user
from firebase_client import get_user_by_email
from firebase_client import get_anomalies
from firebase_client import generate_new_user_id
from firebase_client import generate_new_pin


class TestFirebaseClient(unittest.TestCase): 
    @patch('requests.put')
    #test new registration user and make sure that correct data to firebase 
    def test_register_new_user_success(self, mock_put):
        mock_put.return_value.status_code = 200
        mock_put.return_value.json.return_value = {}
        mock_put.return_value.raise_for_status = MagicMock()
        result = register_new_user(name="Austin",email="austin@test.com",password="fafadfa", method="QR")
        
        mock_put.assert_called_once()
        self.assertIn('generated_user_id', result)
        self.assertIn('generated_pin', result)
        
        
        
    @patch('requests.get')
    def test_get_user_by_email_found(self, mock_get):
        # get user by email 
        mock_get.return_value.status_code = 200
        mock_get.return_value.raise_for_status = MagicMock()
        mock_get.return_value.json.return_value = {
            "USER1234": {
                "userid": "USER1234", #I put here for random number for id 
                "name": "Austin",
                "email": "austin@test.com",
                "pin": "1976",
                "password": "fafadfa",
                "method": "QR"
            }
        }
        result = get_user_by_email("austin@test.com")
        self.assertIsNotNone(result)
        self.assertEqual(result['name'], 'Austin')
        self.assertEqual(result['email'], 'austin@test.com')
        self.assertEqual(result['id'], 'USER1234')
        
    @patch('requests.get')
    #Test that get_user_by_email returns None when user not found
    def test_get_user_by_email_not_found(self, mock_get):
        mock_get.return_value.status_code = 200
        mock_get.return_value.raise_for_status = MagicMock()
        mock_get.return_value.json.return_value = None
        result = get_user_by_email("notfound@test.com")
        self.assertIsNone(result)
        
    @patch('requests.get')
    #Test that get_anomalies only returns failed access entries
    def test_get_anomalies_returns_failed_only(self, mock_get):
        mock_get.return_value.status_code = 200
        mock_get.return_value.raise_for_status = MagicMock()
        mock_get.return_value.json.return_value = {
            "1": {"timestamp": "2026-03-12T14:00:00Z", "userid": "U1", "method": "PIN",  "success": 0},
            "2": {"timestamp": "2026-03-12T13:00:00Z", "userid": "U2", "method": "QR",   "success": 1},
            "3": {"timestamp": "2026-03-12T12:00:00Z", "userid": "U3", "method": "RFID", "success": 0},
        }
        result = get_anomalies()
        # Only failed entries returned (success == 0)
        self.assertEqual(len(result), 2)
        for entry in result:
            self.assertEqual(entry['success'], 0)
            
    @patch('requests.get')
    #Test that get_anomalies returns empty list when no data
    def test_get_anomalies_empty_firebase(self, mock_get):
        mock_get.return_value.status_code = 200
        mock_get.return_value.raise_for_status = MagicMock()
        mock_get.return_value.json.return_value = None
        result = get_anomalies()
        self.assertEqual(result, [])
        
class TestUserIDValidity(unittest.TestCase):
    def test_user_id_starts_with_USER(self):
        user_id = generate_new_user_id()
        self.assertTrue(user_id.startswith('USER'), f"Expected user ID to start with USER, actual user id: {user_id}")
 
    def test_user_id_is_unique(self):
        id1 = generate_new_user_id()
        id2 = generate_new_user_id()
        self.assertNotEqual(id1, id2)
        
        
class TestPINValidity(unittest.TestCase):
    def test_pin_is_4_digits(self):
        pin = generate_new_pin()
        self.assertEqual(len(pin), 4, f"Expected PIN length 4, actual length: {len(pin)}")
        
    def test_pin_range_0000_to_9999(self):
        pin = generate_new_pin()
        pin_int = int(pin)
        self.assertGreaterEqual(pin_int, 0)
        self.assertLessEqual(pin_int, 9999)

if __name__ == '__main__':
    unittest.main(verbosity=2) 

